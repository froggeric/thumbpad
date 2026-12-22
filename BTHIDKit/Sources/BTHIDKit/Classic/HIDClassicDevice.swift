#if os(macOS)
    import Combine
    import Foundation
    @preconcurrency import IOBluetooth
    @preconcurrency import IOBluetoothUI
    import os
    import SwiftUI

    /// macOS LE advertises BR/EDR and host may miss Classic profile
    @MainActor
    public final class HIDClassicDevice: NSObject, ObservableObject {
        @Published public private(set) var state: ControllerState = .unknown
        @Published public private(set) var pairedDevices: [PairedDevice] = []
        @Published public private(set) var connectedAddress: String?
        @Published public private(set) var lastError: String?
        @Published public private(set) var batteryLevel: UInt8 = 100
        @Published public private(set) var isSDPPublished = false
        @Published public private(set) var isReady = false

        private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "", category: "HIDClassicDevice")

        public let profile: any HIDProfile
        private var identity: HIDIdentity {
            profile.identity
        }

        private var serviceRecords: [IOBluetoothSDPServiceRecord] = []
        private var device: IOBluetoothDevice?
        private var controlChannel: IOBluetoothL2CAPChannel?
        private var interruptChannel: IOBluetoothL2CAPChannel?
        private var pending: HIDReportQueue<UInt8>
        private let interruptSlot = L2CAPWriteSlot()
        private let controlSlot = L2CAPWriteSlot()
        /// control replies queue in order: each host request needs its own answer,
        /// and they are not coalescable the way motion is
        private var controlQueue = ControlReplyQueue()
        /// counts refused control writes, since a refusal produces no completion
        private var controlAttempts = 0
        /// stamped into every write, so a completion from a channel that has
        /// already been replaced cannot free the current one's buffer
        private var generation: UInt = 0
        @Published public private(set) var isConnecting = false

        /// seeded so early GET_REPORT is valid
        private var lastReports: [UInt8: Data]
        private var protocolMode: UInt8 = 0x01
        /// SET_IDLE rate not enforced
        private var idleRate: UInt8 = 0

        private let defaults: UserDefaults = .standard

        public enum ControllerState: Equatable {
            case unknown, poweredOff, poweredOn
        }

        public init(profile: any HIDProfile) {
            self.profile = profile
            lastReports = profile.identity.seedReports
            let queue = HIDReportQueue(pointerTarget: profile.identity.pointerReportID) { motion in
                Data([
                    motion.buttons,
                    UInt8(bitPattern: saturatedInt8(motion.dx)),
                    UInt8(bitPattern: saturatedInt8(motion.dy)),
                    UInt8(bitPattern: saturatedInt8(motion.wheel))
                ])
            }
            pending = queue
            super.init()
            queue.onDrop = { [weak self] count in
                self?.log.error("dropped \(count, privacy: .public) queued reports, host is not draining")
            }
        }

        /// reports the queue is still holding, so a stalled host shows up as a
        /// backlog that never drains
        public var queuedReports: Int {
            pending.count
        }

        /// reports the queue discarded because the host stopped accepting them
        public var droppedReports: Int {
            pending.droppedReports
        }

        public func start() {}

        public func stop() {
            disconnect()
            unpublishService()
        }

        public func publishService() {
            guard serviceRecords.isEmpty else { return }
            let dicts = [SDPRecord.buildHID(identity)] + (identity.classicDeviceID ? [SDPRecord.buildDeviceID(identity.pnp)] : [])
            for dict in dicts {
                guard let record = IOBluetoothSDPServiceRecord.publishedServiceRecord(with: dict) else {
                    lastError = L10n.ErrorMessage.sdpPublishFailed
                    log.error("publishedServiceRecord returned nil")
                    unpublishService()
                    return
                }
                serviceRecords.append(record)
                var handle: BluetoothSDPServiceRecordHandle = 0
                _ = record.getHandle(&handle)
                log.info("SDP service published; handle=\(handle, privacy: .public)")
            }
            isSDPPublished = true
        }

        public func unpublishService() {
            serviceRecords.forEach { $0.remove() }
            serviceRecords.removeAll()
            isSDPPublished = false
        }

        /// only show peers added via pair modal
        public func refreshPairedDevices() {
            var collected = _loadStoredDevices()
            for i in collected.indices {
                collected[i].isConnected = _isClassicAclUp(addressID: collected[i].id)
            }
            pairedDevices = collected
        }

        /// private getter via KVC
        fileprivate nonisolated static func _privateBool(_ object: AnyObject, key: String) -> Bool {
            guard let ns = object as? NSObject else { return false }
            let value = ns.value(forKey: key)
            return (value as? Bool) ?? ((value as? NSNumber)?.boolValue ?? false)
        }

        private func _loadStoredDevices() -> [PairedDevice] {
            guard let data = defaults.data(forKey: HIDSettings.classicDevicesKey) else { return [] }
            return (try? JSONDecoder().decode([PairedDevice].self, from: data)) ?? []
        }

        private func _saveStoredDevices(_ list: [PairedDevice]) {
            let data = try? JSONEncoder().encode(list)
            defaults.set(data, forKey: HIDSettings.classicDevicesKey)
        }

        private func _isClassicAclUp(addressID: String) -> Bool {
            guard let dev = _lookup(addressID: addressID) else { return false }
            return dev.isConnected()
        }

        private func _rememberDevice(_ entry: PairedDevice) {
            var list = _loadStoredDevices()
            if list.contains(where: { $0.id == entry.id }) { return }
            list.append(entry)
            _saveStoredDevices(list)
        }

        /// does not unpair at OS level
        public func forgetDevice(id: String) {
            var list = _loadStoredDevices()
            list.removeAll { $0.id == id }
            _saveStoredDevices(list)
            refreshPairedDevices()
        }

        /// temporarily flips CoD so scanners see HID device
        @discardableResult
        public func presentPairingPicker(title: String, message: String) -> PairedDevice? {
            guard let selector = IOBluetoothDeviceSelectorController.deviceSelector() else {
                lastError = L10n.ErrorMessage.sdpPublishFailed
                return nil
            }
            publishService()

            if let host = IOBluetoothHostController.default() {
                host.setClassOfDevice(identity.classOfDevice, forTimeInterval: 120.0)
            }
            selector.setTitle(title)
            selector.setHeader(L10n.Classic.pairWindowHeader)
            selector.setDescriptionText(message)
            let response = selector.runModal()
            guard response == kIOBluetoothUISuccess else {
                return nil
            }
            let results = selector.getResults() as? [IOBluetoothDevice] ?? []

            guard let picked = results.first else {
                return nil
            }
            let entry = PairedDevice(
                id: _canonicalAddress(picked.addressString ?? ""),
                name: picked.name ?? picked.addressString ?? L10n.Device.unknownName,
                isConnected: picked.isConnected()
            )
            _rememberDevice(entry)
            refreshPairedDevices()
            return entry
        }

        public func connect(to peer: PairedDevice) {
            guard !isConnecting else { return }
            publishService()
            guard let target = _lookup(addressID: peer.id) else {
                lastError = L10n.ErrorMessage.deviceNotPaired(peer.name)
                return
            }
            disconnect()
            device = target
            isConnecting = true
            let addressStr = target.addressString ?? "?"
            log.info("opening ACL to \(addressStr, privacy: .public)")

            if !target.isConnected() {
                let aclResult = target.openConnection()
                if aclResult != kIOReturnSuccess {
                    lastError = L10n.ErrorMessage.openConnectionFailed(Self._ioReturnCode(aclResult))
                    log.error("openConnection failed \(Self._ioReturnCode(aclResult), privacy: .public)")
                    isConnecting = false
                    device = nil
                    return
                }
            }

            var control: IOBluetoothL2CAPChannel?
            let controlResult = target.openL2CAPChannelSync(&control, withPSM: BluetoothL2CAPPSM(0x0011), delegate: self)
            if controlResult != kIOReturnSuccess || control == nil {
                lastError = L10n.ErrorMessage.openL2CAPFailed(0x0011, Self._ioReturnCode(controlResult))
                log.error("L2CAP PSM 0x0011 open failed \(Self._ioReturnCode(controlResult), privacy: .public)")
                target.closeConnection()
                device = nil
                isConnecting = false
                return
            }
            log.info("control L2CAP open")

            var interrupt: IOBluetoothL2CAPChannel?
            let interruptResult = target.openL2CAPChannelSync(&interrupt, withPSM: BluetoothL2CAPPSM(0x0013), delegate: self)
            if interruptResult != kIOReturnSuccess || interrupt == nil {
                lastError = L10n.ErrorMessage.openL2CAPFailed(0x0013, Self._ioReturnCode(interruptResult))
                log.error("L2CAP PSM 0x0013 open failed \(Self._ioReturnCode(interruptResult), privacy: .public)")
                control?.close()
                target.closeConnection()
                device = nil
                isConnecting = false
                return
            }
            log.info("interrupt L2CAP open")

            interruptSlot.reclaimAbandoned()
            controlSlot.reclaimAbandoned()
            generation = generation % UInt(UInt32.max) + 1
            controlChannel = control
            interruptChannel = interrupt
            connectedAddress = Self._canonicalAddress(addressStr)
            isReady = true
            isConnecting = false
            profile.connect(host: addressStr) { [weak self] id, data in self?.send(id, data) }
            refreshPairedDevices()
        }

        public func disconnect() {
            pending.clear()
            controlQueue.removeAll()
            controlAttempts = 0
            // the channels are still open here, so a write may still be reading,
            // and the slot parks that buffer instead of freeing it underneath
            interruptSlot.abandon()
            controlSlot.abandon()
            profile.disconnect()
            controlChannel?.close()
            interruptChannel?.close()
            controlChannel = nil
            interruptChannel = nil
            device?.closeConnection()
            device = nil
            connectedAddress = nil
            isReady = false
            isConnecting = false
        }

        public func send(_ id: UInt8, _ data: Data) {
            _sendInputReport(id, payload: data)
        }

        public func updateBatteryLevel(_ level: UInt8) {
            let clamped = min(level, 100)
            batteryLevel = clamped
            profile.battery(clamped)
            if let id = identity.batteryReportID { _sendInputReport(id, payload: Data([clamped])) }
        }

        private func _refreshState() {
            let host = IOBluetoothHostController.default()
            guard let power = host?.powerState else { state = .unknown; return }
            if power == kBluetoothHCIPowerStateON {
                state = .poweredOn
            } else if power == kBluetoothHCIPowerStateOFF {
                state = .poweredOff
            } else {
                state = .unknown
            }
        }

        private nonisolated static func _canonicalAddress(_ raw: String) -> String {
            raw.lowercased().filter(\.isHexDigit)
        }

        private func _canonicalAddress(_ raw: String) -> String {
            Self._canonicalAddress(raw)
        }

        private func _lookup(addressID: String) -> IOBluetoothDevice? {
            // pairedDevices() can return stale reference
            let formatted = _formatAddressForLookup(addressID)
            return IOBluetoothDevice(addressString: formatted)
        }

        private func _formatAddressForLookup(_ canonical: String) -> String {
            canonical.groupedInPairs(separator: "-")
        }

        private func _sendInputReport(_ reportID: UInt8, payload: Data) {
            lastReports[reportID] = payload
            guard interruptChannel != nil else { return }
            if reportID == identity.pointerReportID, payload.count >= 4 {
                pending.motion(
                    HIDReportQueue.Motion(
                        dx: Int(Int8(bitPattern: payload[payload.startIndex + 1])),
                        dy: Int(Int8(bitPattern: payload[payload.startIndex + 2])),
                        wheel: Int(Int8(bitPattern: payload[payload.startIndex + 3])),
                        buttons: payload[payload.startIndex]
                    ),
                    target: reportID
                )
            } else {
                pending.report(payload, target: reportID)
            }
            drainWrites()
        }

        /// one write in flight, the rest waits for l2capChannelWriteComplete
        private func drainWrites() {
            guard !interruptSlot.isInFlight, let channel = interruptChannel else { return }
            pending.drain(maxCount: 1) { [weak self] payload, reportID in
                guard let self else { return false }
                return write(reportID: reportID, payload: payload, on: channel)
            }
        }

        private func write(reportID: UInt8, payload: Data, on channel: IOBluetoothL2CAPChannel) -> Bool {
            guard let pointer = interruptSlot.prepare(header: 0xA1, reportID: reportID, payload: payload) else {
                return false
            }

            let status = channel.writeAsync(
                pointer, length: interruptSlot.pendingLength, refcon: UnsafeMutableRawPointer(bitPattern: generation)
            )
            guard status == kIOReturnSuccess else {
                interruptSlot.rejected()
                lastError = L10n.ErrorMessage.writeFailed(Self._ioReturnCode(status))
                log.error("writeAsync interrupt failed \(Self._ioReturnCode(status), privacy: .public)")
                return false
            }

            interruptSlot.started()
            return true
        }

        /// the buffer has to outlive the async write, so it is freed here
        private func _writeCompleted() {
            interruptSlot.complete()
            drainWrites()
        }

        private func _controlWriteCompleted() {
            controlSlot.complete()
            drainControlWrites()
        }

        fileprivate nonisolated static func _ioReturnCode(_ code: IOReturn) -> String {
            String(format: "0x%08X", UInt32(bitPattern: code))
        }
    }

    extension HIDClassicDevice: @preconcurrency IOBluetoothL2CAPChannelDelegate {
        public func l2capChannelOpenComplete(_ channel: IOBluetoothL2CAPChannel!, status error: IOReturn) {
            if error != kIOReturnSuccess {
                lastError = L10n.ErrorMessage.openL2CAPFailed(UInt16(channel?.psm ?? 0), Self._ioReturnCode(error))
            }
        }

        public func l2capChannelClosed(_ channel: IOBluetoothL2CAPChannel!) {
            if channel === controlChannel {
                controlChannel = nil
                controlQueue.removeAll()
                controlSlot.abandon()
            }
            if channel === interruptChannel {
                interruptChannel = nil
                pending.clear()
                interruptSlot.abandon()
            }
            if controlChannel == nil, interruptChannel == nil {
                profile.disconnect()
                isReady = false
                connectedAddress = nil
            }
        }

        public func l2capChannelReconfigured(_ channel: IOBluetoothL2CAPChannel!) {}

        public func l2capChannelData(
            _ channel: IOBluetoothL2CAPChannel!,
            data dataPointer: UnsafeMutableRawPointer!,
            length dataLength: Int
        ) {
            let bytes = Data(bytes: dataPointer, count: dataLength)
            _handleHostMessage(on: channel, bytes: bytes)
        }

        public func l2capChannelWriteComplete(
            _ channel: IOBluetoothL2CAPChannel!,
            refcon: UnsafeMutableRawPointer!,
            status error: IOReturn
        ) {
            if error != kIOReturnSuccess {
                log.error("writeComplete error: \(Self._ioReturnCode(error), privacy: .public)")
            }

            // a completion from a channel that has been replaced since is stale,
            // and freeing on it would release a buffer the new channel is reading
            guard let refcon, UInt(bitPattern: refcon) == generation else { return }

            // each channel owns its own slot: a control completion must never free
            // the interrupt buffer that is still being read
            switch channel?.psm {
            case BluetoothL2CAPPSM(0x0013): _writeCompleted()
            case BluetoothL2CAPPSM(0x0011): _controlWriteCompleted()
            default: break
            }
        }

        private func _handleHostMessage(on channel: IOBluetoothL2CAPChannel, bytes: Data) {
            guard let header = bytes.first else { return }
            switch header & 0xF0 {
            case 0x00:
                break
            case 0x10:
                if header & 0x0F == 0x05 { disconnect() }
            case 0x40:
                _handleGetReport(bytes)
            case 0x50:
                _applyOutputReport(bytes)
                _sendControlHandshake(status: .successful)
            case 0x60:
                _sendControlData(header: 0xA0, payload: Data([protocolMode]))
            case 0x70:
                protocolMode = header & 0x01
                _sendControlHandshake(status: .successful)
            case 0x80:
                _sendControlData(header: 0xA0, payload: Data([idleRate]))
            case 0x90:
                if bytes.count >= 2 { idleRate = bytes[1] }
                _sendControlHandshake(status: .successful)
            case 0xA0:
                _applyOutputReport(bytes)
            default:
                _sendControlHandshake(status: .errUnsupportedRequest)
            }
        }

        private func _handleGetReport(_ bytes: Data) {
            let reportType = bytes[0] & 0x03
            let reportID = bytes.count >= 2 ? bytes[1] : 0
            let payload: Data?
            switch ReportType(rawValue: reportType) {
            case .input: payload = lastReports[reportID]
            case .feature where identity.reports.contains { $0.type == .feature }: payload = profile.feature(reportID)
            default:
                _sendControlHandshake(status: .errUnsupportedRequest)
                return
            }
            guard let payload else {
                _sendControlHandshake(status: .errInvalidReportID)
                return
            }
            _sendControlData(header: 0xA0 | reportType, payload: Data([reportID]) + payload)
        }

        private func _applyOutputReport(_ bytes: Data) {
            guard bytes[0] & 0x03 == 0x02, bytes.count >= 3 else { return }
            profile.output(bytes[1], Data(bytes.dropFirst(2)))
        }

        private enum HandshakeStatus: UInt8 {
            case successful = 0x00
            case notReady = 0x01
            case errInvalidReportID = 0x02
            case errUnsupportedRequest = 0x03
            case errInvalidParameter = 0x04
            case errUnknown = 0x0E
            case errFatal = 0x0F
        }

        private func _sendControlHandshake(status: HandshakeStatus) {
            queueControl(header: status.rawValue, payload: Data())
        }

        private func _sendControlData(header: UInt8, payload: Data) {
            queueControl(header: header, payload: payload)
        }

        /// control replies are small and rare, but the channel still reads the
        /// buffer after writeAsync returns, so they queue behind each other.
        /// the reply is queued before the attempt, so a failure cannot lose it
        private func queueControl(header: UInt8, payload: Data) {
            guard controlChannel != nil else { return }
            controlQueue.append(ControlReplyQueue.Reply(header: header, payload: payload))
            drainControlWrites()
        }

        @discardableResult
        private func writeControl(header: UInt8, payload: Data) -> Bool {
            guard let controlChannel,
                  let pointer = controlSlot.prepare(header: header, reportID: nil, payload: payload)
            else { return false }

            let status = controlChannel.writeAsync(
                pointer, length: controlSlot.pendingLength, refcon: UnsafeMutableRawPointer(bitPattern: generation)
            )
            guard status == kIOReturnSuccess else {
                controlSlot.rejected()
                log.error("writeAsync control failed \(Self._ioReturnCode(status), privacy: .public)")
                return false
            }

            controlSlot.started()
            return true
        }

        private func drainControlWrites() {
            guard controlChannel != nil, !controlSlot.isInFlight else { return }
            guard let next = controlQueue.next() else {
                controlAttempts = 0
                return
            }

            if writeControl(header: next.header, payload: next.payload) {
                controlAttempts = 0
                return
            }

            controlQueue.prepend(next)
            controlAttempts += 1
            guard controlAttempts < 3 else {
                // the channel refuses every write, so the link is done
                lastError = L10n.ErrorMessage.writeFailed("control channel refused the write")
                controlAttempts = 0
                disconnect()
                return
            }

            Task { @MainActor [weak self] in self?.drainControlWrites() }
        }
    }

    public struct PairedDevice: Identifiable, Equatable, Codable {
        public let id: String
        public let name: String
        public var isConnected: Bool = false
        public var displayAddress: String {
            id.uppercased().groupedInPairs(separator: ":")
        }

        private enum CodingKeys: String, CodingKey { case id, name }
    }

    private extension String {
        func groupedInPairs(separator: String) -> String {
            stride(from: 0, to: count, by: 2).map {
                let start = index(startIndex, offsetBy: $0)
                let end = index(start, offsetBy: 2, limitedBy: endIndex) ?? endIndex
                return String(self[start ..< end])
            }.joined(separator: separator)
        }
    }
#endif
