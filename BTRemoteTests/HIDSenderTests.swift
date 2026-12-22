@testable import BTRemote
import Foundation
import Testing

@MainActor
private final class Link {
    var sent: [(id: UInt8, data: Data)] = []
}

@Suite("HIDSender")
@MainActor
struct HIDSenderTests {
    @Test("re-attaching the same transport mid drag does not flush the coalescer")
    func attachIsIdempotent() {
        let sender = HIDSender()
        let lowEnergy = Link()
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }

        sender.move(dx: 40, dy: 0, buttons: [])
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }
        #expect(lowEnergy.sent.isEmpty)

        // the queued motion is still there for the frame that follows
        sender.flush()
        #expect(lowEnergy.sent.count == 1)
    }

    @Test("a real transport switch hands the queued motion to the old link first")
    func switchFlushesToPreviousTransport() {
        let sender = HIDSender()
        let lowEnergy = Link()
        let classic = Link()
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }

        sender.move(dx: 60, dy: 0, buttons: [])
        sender.attach("classic") { classic.sent.append((id: $0, data: $1)) }

        #expect(lowEnergy.sent.count == 1)
        #expect(classic.sent.isEmpty)

        sender.move(dx: 5, dy: 0, buttons: [])
        sender.flush()
        #expect(classic.sent.count == 1)
    }

    @Test("a disconnect drops queued motion but keeps the link for the reconnect")
    func dropPendingKeepsLink() {
        let sender = HIDSender()
        let lowEnergy = Link()
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }

        sender.move(dx: 80, dy: 80, buttons: .left)
        sender.dropPending()
        sender.flush()
        #expect(lowEnergy.sent.isEmpty)

        sender.move(dx: 3, dy: 0, buttons: [])
        sender.flush()
        #expect(lowEnergy.sent.count == 1)
    }

    @Test("detach stops delivery until a transport is attached again")
    func detachClearsTheLink() {
        let sender = HIDSender()
        let lowEnergy = Link()
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }
        sender.detach()

        sender.move(dx: 10, dy: 0, buttons: [])
        sender.flush()
        #expect(lowEnergy.sent.isEmpty)

        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }
        sender.move(dx: 10, dy: 0, buttons: [])
        sender.flush()
        #expect(lowEnergy.sent.count == 1)
    }

    @Test("mouse reports leave under the mouse report id")
    func mouseReportID() {
        let sender = HIDSender()
        let lowEnergy = Link()
        sender.attach("lowEnergy") { lowEnergy.sent.append((id: $0, data: $1)) }

        sender.sendMouse(MouseReport(buttons: .left, dX: 1, dY: 0))
        #expect(lowEnergy.sent.first?.id == ReportID.mouse.rawValue)
    }
}
