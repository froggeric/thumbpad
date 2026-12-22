@testable import BTHIDKit
import Foundation
import Testing

/// a fake link: records what was emitted and can refuse writes to model congestion
@MainActor
private final class FakeLink {
    var sent: [(payload: Data, target: UInt8)] = []
    var isReady = true
    var accepted = 0

    func emit(_ payload: Data, _ target: UInt8) -> Bool {
        guard isReady else { return false }
        sent.append((payload, target))
        accepted += 1
        return true
    }

    struct Deltas {
        let dx: Int
        let dy: Int
    }

    func deltas() -> [Deltas] {
        sent.map { entry in
            Deltas(dx: Int(Int8(bitPattern: entry.payload[1])), dy: Int(Int8(bitPattern: entry.payload[2])))
        }
    }
}

@MainActor
private func makeQueue(pointerTarget: UInt8 = 1) -> HIDReportQueue<UInt8> {
    HIDReportQueue(pointerTarget: pointerTarget) { motion in
        Data([
            motion.buttons,
            UInt8(bitPattern: Int8(clamping: motion.dx)),
            UInt8(bitPattern: Int8(clamping: motion.dy)),
            UInt8(bitPattern: Int8(clamping: motion.wheel))
        ])
    }
}

@Suite("HIDReportQueue")
@MainActor
struct HIDReportQueueTests {
    @Test("motion that moves nothing and changes no button queues nothing")
    func emptyMotionQueuesNothing() {
        let queue = makeQueue()
        let link = FakeLink()

        for _ in 0 ..< 5 {
            queue.motion(HIDReportQueue.Motion(dx: 0, dy: 0), target: 1)
            queue.drain { link.emit($0, $1) }
        }
        #expect(link.sent.isEmpty)

        #expect(queue.isEmpty)

        queue.motion(HIDReportQueue.Motion(dx: 3, dy: 0), target: 1)
        queue.drain { link.emit($0, $1) }
        #expect(link.deltas().map(\.dx) == [3])
    }

    @Test("a flick past 127 counts is split instead of clipped")
    func fastFlickSplits() {
        let queue = makeQueue()
        let link = FakeLink()

        queue.motion(HIDReportQueue.Motion(dx: 300, dy: -260), target: 1)
        queue.drain { link.emit($0, $1) }

        let dx = link.deltas().map(\.dx).reduce(0, +)
        let dy = link.deltas().map(\.dy).reduce(0, +)
        #expect(dx == 300)
        #expect(dy == -260)
        #expect(link.deltas().allSatisfy { abs($0.dx) <= 127 && abs($0.dy) <= 127 })
    }

    @Test("motion merges while the link is busy and the newest position wins")
    func motionMergesUnderBackpressure() {
        let queue = makeQueue()
        let link = FakeLink()
        link.isReady = false

        for step in 1 ... 20 {
            queue.motion(HIDReportQueue.Motion(dx: step, dy: 0), target: 1)
            queue.drain { link.emit($0, $1) }
        }
        #expect(link.sent.isEmpty)

        link.isReady = true
        queue.drain { link.emit($0, $1) }
        #expect(link.deltas().map(\.dx).reduce(0, +) == 210)
    }

    @Test("a stalled host at the storage limit drops motion and keeps every control report")
    func overflowDropsMotionOnly() {
        let queue = makeQueue()
        let link = FakeLink()
        link.isReady = false
        var drops: [Int] = []
        queue.onDrop = { drops.append($0) }

        // alternate the button bit so consecutive motion cannot merge, and send a
        // control report every few entries to prove none of them is the victim
        var controlSent = 0
        for step in 0 ..< 700 {
            if step % 20 == 0 {
                queue.report(Data([UInt8(step % 256), 0, 0]), target: 2)
                controlSent += 1
            }
            queue.motion(HIDReportQueue.Motion(dx: 1, buttons: step % 2 == 0 ? 1 : 0), target: 1)
        }

        #expect(queue.droppedReports > 0)
        #expect(queue.count <= 512)
        #expect(!drops.isEmpty)

        link.isReady = true
        queue.drain { link.emit($0, $1) }

        #expect(link.sent.filter { $0.target == 2 }.count == controlSent)
    }

    @Test("overflow after a partial drain keeps the read cursor on the pending report")
    func overflowAfterDrainKeepsCursor() {
        let queue = makeQueue()
        let link = FakeLink()

        queue.report(Data([1]), target: 2)
        queue.report(Data([2]), target: 2)
        queue.drain(maxCount: 1) { link.emit($0, $1) }
        #expect(link.sent.map(\.payload) == [Data([1])])

        // the host stalls with one entry already consumed, then the UI overflows it
        link.isReady = false
        for step in 0 ..< 600 {
            queue.motion(HIDReportQueue.Motion(dx: 1, buttons: step % 2 == 0 ? 1 : 0), target: 1)
        }

        link.isReady = true
        queue.drain { link.emit($0, $1) }

        // the consumed entry must not be replayed, and the queued control report
        // must still be there behind the motion
        let afterDrain = link.sent.dropFirst()
        #expect(afterDrain.allSatisfy { $0.payload != Data([1]) })
        #expect(link.sent.contains { $0.payload == Data([2]) })
        #expect(queue.isEmpty)
    }

    @Test("a consumed prefix is dropped instead of growing with every drain")
    func consumedPrefixIsCompacted() {
        let queue = makeQueue()
        let link = FakeLink()

        // drain one report at a time with many still pending, which leaves the
        // cursor far from zero without ever reaching the storage limit
        for step in 0 ..< 200 {
            queue.report(Data([UInt8(step % 250)]), target: 2)
        }
        for _ in 0 ..< 150 {
            queue.drain(maxCount: 1) { link.emit($0, $1) }
        }

        #expect(queue.count == 50)
        #expect(link.sent.count == 150)
        #expect(queue.droppedReports == 0)
        // the consumed prefix is bounded instead of kept for the whole run
        #expect(queue.storageCount <= queue.count + 64)
    }

    @Test("a drain that ends on a refusal still drops its consumed prefix")
    func backpressureExitCompacts() {
        let queue = makeQueue()
        let link = FakeLink()

        for step in 0 ..< 200 {
            queue.report(Data([UInt8(step % 250)]), target: 2)
        }

        // accept 150, refuse the rest: the drain returns through the guard
        var accepted = 0
        queue.drain { payload, target in
            guard accepted < 150 else { return false }
            accepted += 1
            link.sent.append((payload, target))
            return true
        }

        #expect(link.sent.count == 150)
        #expect(queue.count == 50)
        #expect(queue.storageCount == 50)
        #expect(queue.droppedReports == 0)
    }

    @Test("a host that keeps stalling is storage bounded even without motion to spare")
    func overflowFallbackIsBounded() {
        let queue = makeQueue()
        var drops = 0
        queue.onDrop = { _ in drops += 1 }

        for step in 0 ..< 900 {
            queue.report(Data([UInt8(step % 256), 1, 1]), target: 2)
        }

        #expect(queue.count <= 512)
        #expect(queue.droppedReports > 0)
        #expect(drops == queue.droppedReports)
    }

    @Test("press, drag and release keep their order under backpressure")
    func buttonTransitionKeepsOrder() {
        let queue = makeQueue()
        let link = FakeLink()
        link.isReady = false

        queue.motion(HIDReportQueue.Motion(buttons: 1), target: 1)
        queue.motion(HIDReportQueue.Motion(dx: 4, buttons: 1), target: 1)
        queue.motion(HIDReportQueue.Motion(dx: 4, buttons: 1), target: 1)
        queue.drain { link.emit($0, $1) }
        queue.motion(HIDReportQueue.Motion(buttons: 0), target: 1)
        queue.drain { link.emit($0, $1) }

        link.isReady = true
        queue.drain { link.emit($0, $1) }

        let buttons = link.sent.map { $0.payload[0] }
        #expect(buttons.first == 1)
        #expect(buttons.last == 0)
        #expect(link.deltas().map(\.dx).reduce(0, +) == 8)
    }

    @Test("the drain budget stops at maxCount and leaves the rest queued")
    func drainBudget() {
        let queue = makeQueue()
        let link = FakeLink()

        queue.report(Data([1]), target: 2)
        queue.report(Data([2]), target: 2)
        queue.report(Data([3]), target: 2)

        queue.drain(maxCount: 1) { link.emit($0, $1) }
        #expect(link.sent.count == 1)
        #expect(queue.count == 2)

        queue.drain(maxCount: 1) { link.emit($0, $1) }
        queue.drain(maxCount: 1) { link.emit($0, $1) }
        #expect(link.sent.map(\.payload) == [Data([1]), Data([2]), Data([3])])
        #expect(queue.isEmpty)
    }

    @Test("clear drops whatever the previous host still owed")
    func clearOnDisconnect() {
        let queue = makeQueue()
        queue.report(Data([1]), target: 2)
        queue.motion(HIDReportQueue.Motion(dx: 9, dy: 9), target: 1)
        queue.clear()
        #expect(queue.isEmpty)
    }
}
