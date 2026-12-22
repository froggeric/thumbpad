#if os(iOS)
    import Foundation
    import WatchConnectivity

    /// accepts media commands from the watch app and replays them on the HID link
    @MainActor
    final class WatchCommandReceiver: NSObject, ObservableObject {
        private var hid: HIDInput?
        private var session: WCSession?
        private var commandQueue: [WatchCommand] = []
        private var isDrainingCommands = false

        override init() {
            super.init()

            guard WCSession.isSupported() else { return }
            let session = WCSession.default
            self.session = session
            session.delegate = self
            session.activate()
        }

        /// the hid input only exists once the app builds its state objects
        func attach(_ hid: HIDInput) {
            self.hid = hid
        }

        private var hasActiveTarget: Bool {
            hid?.isConnected == true
        }

        private func enqueue(_ command: WatchCommand) {
            guard hasActiveTarget else { return }

            commandQueue.append(command)
            guard !isDrainingCommands else { return }
            isDrainingCommands = true

            Task { @MainActor [weak self] in
                await self?.drainCommands()
            }
        }

        private func drainCommands() async {
            while !commandQueue.isEmpty {
                let command = commandQueue.removeFirst()
                await execute(command)
            }
            isDrainingCommands = false
        }

        private func execute(_ command: WatchCommand) async {
            switch command {
            case .previous:
                await sendKey(.upArrow)
            case .togglePlayback:
                await sendKey(.space)
            case .next:
                await sendKey(.downArrow)
            case .volumeDown:
                await sendConsumer(.volumeDown)
            case .volumeUp:
                await sendConsumer(.volumeUp)
            }
        }

        private func sendKey(_ key: Keycode) async {
            hid?.sendKeyboard(KeyboardReport(keys: [key]))
            await paceReport()
            hid?.sendKeyboard(.zero)
            await paceReport()
        }

        private func sendConsumer(_ key: ConsumerKey) async {
            hid?.sendConsumer(ConsumerReport(key: key))
            await paceReport()
            hid?.sendConsumer(.zero)
            await paceReport()
        }

        private func paceReport() async {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    extension WatchCommandReceiver: WCSessionDelegate {
        nonisolated func session(
            _: WCSession,
            activationDidCompleteWith _: WCSessionActivationState,
            error _: Error?
        ) {}

        nonisolated func sessionDidBecomeInactive(_: WCSession) {}

        nonisolated func sessionDidDeactivate(_ session: WCSession) {
            session.activate()
        }

        nonisolated func session(
            _: WCSession,
            didReceiveMessage message: [String: Any]
        ) {
            guard let rawCommand = message[WatchCommand.messageKey] as? String,
                  let command = WatchCommand(rawValue: rawCommand)
            else {
                return
            }

            Task { @MainActor [weak self] in
                self?.enqueue(command)
            }
        }
    }
#endif
