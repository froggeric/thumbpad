@testable import BTHIDKit
import Foundation
import Testing

@Suite("L2CAPWriteSlot")
struct L2CAPWriteSlotTests {
    @Test("a prepared report carries the header, the report id and the payload")
    func prepareBuildsTheFrame() {
        let slot = L2CAPWriteSlot()
        let pointer = slot.prepare(header: 0xA1, reportID: 2, payload: Data([1, 2, 3]))

        let pointerValue = try? #require(pointer)
        #expect(slot.pendingLength == 5)
        #expect(slot.isInFlight)
        if let pointerValue {
            let bytes = UnsafeRawBufferPointer(start: pointerValue, count: Int(slot.pendingLength))
            #expect(Array(bytes) == [0xA1, 2, 1, 2, 3])
        }
        slot.complete()
    }

    @Test("a control frame is one header byte with no report id")
    func controlFrameHasNoReportID() {
        let slot = L2CAPWriteSlot()
        guard let pointer = slot.prepare(header: 0x00, reportID: nil, payload: Data()) else {
            Issue.record("prepare refused a free slot")
            return
        }
        #expect(slot.pendingLength == 1)
        let bytes = UnsafeRawBufferPointer(start: pointer, count: 1)
        #expect(Array(bytes) == [0x00])
        slot.complete()
    }

    @Test("a second prepare is refused while the channel is still reading the first")
    func prepareRefusesWhileInFlight() {
        let slot = L2CAPWriteSlot()
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([9])) != nil)
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([8])) == nil)
        #expect(slot.isInFlight)
        slot.complete()
        #expect(!slot.isInFlight)
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([8])) != nil)
        slot.complete()
    }

    @Test("a rejected write frees the buffer and lets the next one through")
    func rejectedFreesImmediately() {
        let slot = L2CAPWriteSlot()
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([1])) != nil)
        slot.rejected()
        #expect(!slot.isInFlight)
        #expect(slot.pendingPointer == nil)
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([2])) != nil)
        slot.complete()
    }

    @Test("tearing the channel down mid write keeps the buffer until completion")
    func abandonWaitsForCompletion() {
        let slot = L2CAPWriteSlot()
        let pointer = slot.prepare(header: 0xA1, reportID: 1, payload: Data([1, 2]))
        slot.abandon()

        // the channel still owns the bytes, so the slot must not have handed the
        // same storage to a new write
        #expect(slot.isInFlight)
        #expect(slot.pendingPointer == pointer)

        slot.complete()
        #expect(!slot.isInFlight)
        #expect(slot.pendingPointer == nil)
        slot.reclaimAbandoned()
    }

    @Test("a completion that never arrives is freed at the next connect, not parked again")
    func reclaimFreesTheLeakedBuffer() {
        let slot = L2CAPWriteSlot()
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([1])) != nil)
        slot.abandon()
        slot.reclaimAbandoned()

        #expect(!slot.isInFlight)
        #expect(slot.pendingPointer == nil)
        #expect(slot.parkedBuffers == 0)
        #expect(slot.prepare(header: 0xA1, reportID: 1, payload: Data([3])) != nil)
        slot.complete()
    }

    @Test("two slots never share a buffer, so a control completion frees only control")
    func slotsAreIndependent() {
        let interrupt = L2CAPWriteSlot()
        let control = L2CAPWriteSlot()

        let interruptPointer = interrupt.prepare(header: 0xA1, reportID: 1, payload: Data([1]))
        #expect(control.prepare(header: 0x00, reportID: nil, payload: Data()) != nil)
        #expect(interruptPointer != control.pendingPointer)

        // the control channel finishes first: the interrupt write is still out
        control.complete()
        #expect(interrupt.isInFlight)
        #expect(interrupt.pendingPointer == interruptPointer)

        interrupt.complete()
        #expect(!interrupt.isInFlight)
    }
}
