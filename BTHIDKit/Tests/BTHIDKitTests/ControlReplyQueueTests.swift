@testable import BTHIDKit
import Foundation
import Testing

@Suite("ControlReplyQueue")
struct ControlReplyQueueTests {
    private func reply(_ header: UInt8, _ payload: UInt8) -> ControlReplyQueue.Reply {
        ControlReplyQueue.Reply(header: header, payload: Data([payload]))
    }

    @Test("replies that arrive while one is in flight keep their order")
    func repliesStayInOrder() {
        var queue = ControlReplyQueue()

        // three host requests before the first completion
        queue.append(reply(0x00, 1))
        queue.append(reply(0xA0, 2))
        queue.append(reply(0x00, 3))
        #expect(queue.count == 3)

        #expect(queue.next() == reply(0x00, 1))
        #expect(queue.next() == reply(0xA0, 2))
        #expect(queue.next() == reply(0x00, 3))
        #expect(queue.isEmpty)
        #expect(queue.next() == nil)
    }

    @Test("a failed write puts its reply back at the front")
    func failedWriteIsRetriedFirst() {
        var queue = ControlReplyQueue()
        queue.append(reply(0x00, 1))
        queue.append(reply(0x00, 2))

        let first = queue.next()
        #expect(first == reply(0x00, 1))
        if let first {
            queue.prepend(first)
        }
        #expect(queue.next() == reply(0x00, 1))
        #expect(queue.next() == reply(0x00, 2))
    }

    @Test("closing the channel drops the replies meant for it")
    func removeAllDropsPending() {
        var queue = ControlReplyQueue()
        queue.append(reply(0x00, 1))
        queue.removeAll()
        #expect(queue.isEmpty)
    }
}
