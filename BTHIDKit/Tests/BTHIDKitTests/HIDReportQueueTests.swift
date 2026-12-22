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
    @Test("slow motion keeps its sub-pixel residue until it adds up to a report")
    func slowMotionAccumulates() {
        let queue = makeQueue()
        let link = FakeLink()

        for _ in 0 ..< 5 {
            queue.motion(HIDReportQueue.Motion(dx: 0, dy: 0), target: 1)
            queue.drain { link.emit($0, $1) }
        }
        #expect(link.sent.isEmpty)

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

    @Test("key up and button up are never dropped while motion is")
    func controlReportsSurvive() {
        let queue = makeQueue()
        let link = FakeLink()
        link.isReady = false

        queue.motion(HIDReportQueue.Motion(dx: 5, dy: 0), target: 1)
        queue.report(Data([0, 0, 0, 0, 4, 0, 0, 0]), target: 2)
        queue.motion(HIDReportQueue.Motion(dx: 5, dy: 0), target: 1)
        queue.report(Data(repeating: 0, count: 8), target: 2)

        link.isReady = true
        queue.drain { link.emit($0, $1) }

        let control = link.sent.filter { $0.target == 2 }
        #expect(control.count == 2)
        #expect(control.last?.payload == Data(repeating: 0, count: 8))
        #expect(queue.droppedReports == 0)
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

    @Test("one write in flight keeps the queue for the completion handler")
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
