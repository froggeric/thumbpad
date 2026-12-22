import Foundation

/// -128 is a reserved value in some host HID stacks, so deltas stop at 127
public func saturatedInt8(_ value: Int) -> Int8 {
    Int8(max(-127, min(127, value)))
}

/// holds input reports for a link that can push one report at a time.
///
/// motion is merged into the tail of the queue so a congested link catches up with
/// the newest pointer position instead of replaying stale ones. every other report
/// is a control transition, key up and button up included, so those keep their order
/// and only get dropped when the host stops draining altogether.
@MainActor
public final class HIDReportQueue<Target: Hashable> {
    public struct Motion {
        public var dx: Int
        public var dy: Int
        public var wheel: Int
        public var buttons: UInt8

        public init(dx: Int = 0, dy: Int = 0, wheel: Int = 0, buttons: UInt8 = 0) {
            self.dx = dx
            self.dy = dy
            self.wheel = wheel
            self.buttons = buttons
        }

        var isEmpty: Bool {
            dx == 0 && dy == 0 && wheel == 0
        }
    }

    private enum Item {
        case report(Data, Target)
        case motion(Motion, Target)
    }

    /// a host that never drains stops growing here instead of costing memory
    private static var storageLimit: Int { 512 }
    /// consumed entries kept before the prefix is dropped
    private static var compactThreshold: Int { 64 }

    public private(set) var droppedReports = 0
    /// called with the running count when a report is discarded
    public var onDrop: ((Int) -> Void)?

    /// set once the transport knows which endpoint carries pointer motion
    public var pointerTarget: Target?
    private let motionPayload: (Motion) -> Data
    private var items: [Item] = []
    private var readIndex = 0
    /// button state of the most recent motion item queued or emitted
    private var lastButtons: UInt8 = 0

    /// `motionPayload` turns merged deltas back into a report for this transport
    public init(pointerTarget: Target?, motionPayload: @escaping (Motion) -> Data) {
        self.pointerTarget = pointerTarget
        self.motionPayload = motionPayload
    }

    public var isEmpty: Bool {
        readIndex >= items.count
    }

    /// reports waiting, a merged motion counts as one
    public var count: Int {
        items.count - readIndex
    }

    /// entries held in storage, consumed ones included, so a test can prove the
    /// prefix is dropped rather than kept
    var storageCount: Int {
        items.count
    }

    public func report(_ payload: Data, target: Target) {
        makeRoom()
        items.append(.report(payload, target))
    }

    /// relative deltas merge into the tail, since anything already queued behind
    /// them is a transition that has to reach the host first
    public func motion(_ motion: Motion, target: Target) {
        guard let pointerTarget, target == pointerTarget else {
            report(motionPayload(motion), target: target)
            return
        }

        if case let .motion(pending, pendingTarget)? = items.last, pending.buttons == motion.buttons {
            var merged = pending
            merged.dx += motion.dx
            merged.dy += motion.dy
            merged.wheel += motion.wheel
            items[items.count - 1] = .motion(merged, pendingTarget)
            return
        }

        // nothing moved and nothing changed, so there is no report to send
        if motion.isEmpty, motion.buttons == lastButtons { return }

        makeRoom()
        items.append(.motion(motion, target))
        lastButtons = motion.buttons
    }

    /// pushes as much as the link accepts. `emit` returns false once the link asks
    /// for the next report to wait, and the remainder stays queued.
    @discardableResult
    public func drain(maxCount: Int = .max, _ emit: (Data, Target) -> Bool) -> Bool {
        // a link that accepts a few reports and then refuses one leaves through
        // the guard below, so the prefix has to be dropped on every path
        defer { compact() }
        var progressed = false
        var emitted = 0

        while readIndex < items.count, emitted < maxCount {
            switch items[readIndex] {
            case let .report(payload, target):
                guard emit(payload, target) else { return progressed }
                progressed = true
                emitted += 1
                readIndex += 1

            case let .motion(pending, target):
                let step = Motion(
                    dx: steps(pending.dx),
                    dy: steps(pending.dy),
                    wheel: steps(pending.wheel),
                    buttons: pending.buttons
                )
                guard emit(motionPayload(step), target) else { return progressed }
                progressed = true
                emitted += 1
                lastButtons = step.buttons

                var rest = pending
                rest.dx -= step.dx
                rest.dy -= step.dy
                rest.wheel -= step.wheel
                if rest.isEmpty {
                    readIndex += 1
                } else {
                    items[readIndex] = .motion(rest, target)
                }
            }
        }

        return progressed
    }

    public func clear() {
        items.removeAll()
        readIndex = 0
        lastButtons = 0
    }

    /// motion is the only thing worth discarding: a control report is a key or
    /// button transition, and losing one leaves the host with a stuck key
    private func makeRoom() {
        guard count >= Self.storageLimit else { return }

        // both branches remove at or after the read cursor, so the cursor keeps
        // pointing at the same pending report
        if let index = items[readIndex...].firstIndex(where: isMotion) {
            items.remove(at: index)
        } else {
            items.remove(at: readIndex)
        }

        droppedReports += 1
        onDrop?(droppedReports)
    }

    private func isMotion(_ item: Item) -> Bool {
        if case .motion = item { return true }
        return false
    }

    /// a consumed prefix keeps its memory until it is dropped, and a link that
    /// drains a few reports at a time would otherwise grow it for as long as it runs
    private func compact() {
        if readIndex >= items.count {
            items.removeAll(keepingCapacity: true)
            readIndex = 0
        } else if readIndex > Self.compactThreshold, readIndex > count {
            items.removeFirst(readIndex)
            readIndex = 0
        }
    }

    /// relative fields are signed bytes, and -128 reads as an overflow on some hosts
    private func steps(_ value: Int) -> Int {
        max(-127, min(127, value))
    }
}
