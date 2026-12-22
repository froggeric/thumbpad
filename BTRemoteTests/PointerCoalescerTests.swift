@testable import BTRemote
import Foundation
import Testing

@MainActor
private func makeCoalescer() -> (PointerCoalescer, ManualFrameDriver, () -> [MouseReport]) {
    let driver = ManualFrameDriver()
    let box = ReportBox()
    let coalescer = PointerCoalescer(driver: driver) { box.reports.append($0) }
    return (coalescer, driver, { box.reports })
}

@MainActor
private final class ReportBox {
    var reports: [MouseReport] = []
}

@Suite("PointerCoalescer")
@MainActor
struct PointerCoalescerTests {
    @Test("fractional motion adds up across frames instead of truncating to nothing")
    func fractionalAccumulates() {
        let (coalescer, driver, reports) = makeCoalescer()

        // 0.2 of a point per frame never reaches a whole count on its own, which
        // is exactly the case that used to clamp to zero and stall the pointer
        for _ in 0 ..< 2 {
            coalescer.add(dx: 0.2, dy: 0, buttons: [])
            driver.fire()
        }
        #expect(reports().isEmpty)

        for _ in 0 ..< 3 {
            coalescer.add(dx: 0.2, dy: 0, buttons: [])
            driver.fire()
        }
        #expect(reports().map { Int($0.dX) }.reduce(0, +) == 1)
    }

    @Test("a flick past the report range is split, and the sum is preserved")
    func flickSplits() {
        let (coalescer, driver, reports) = makeCoalescer()

        coalescer.add(dx: 300, dy: -260, buttons: [])
        driver.fire()

        #expect(reports().map(\.dX).reduce(0) { $0 + Int($1) } == 300)
        #expect(reports().map(\.dY).reduce(0) { $0 + Int($1) } == -260)
        #expect(reports().allSatisfy { abs(Int($0.dX)) <= 127 && abs(Int($0.dY)) <= 127 })
    }

    @Test("the driver starts on the first move and winds down after the grace period")
    func driverLifecycle() {
        let (coalescer, driver, _) = makeCoalescer()

        coalescer.add(dx: 5, dy: 0, buttons: [])
        #expect(driver.isRunning)
        #expect(driver.startCount == 1)

        driver.fire()
        #expect(driver.isRunning)

        // a drag pausing between strokes must not tear the driver down
        for _ in 0 ..< 100 {
            driver.fire()
        }
        #expect(driver.isRunning)

        for _ in 0 ..< 50 {
            driver.fire()
        }
        #expect(!driver.isRunning)
        #expect(driver.stopCount == 1)
    }

    @Test("more movement inside the grace period reuses the running driver")
    func warmDriverIsReused() {
        let (coalescer, driver, _) = makeCoalescer()

        for _ in 0 ..< 10 {
            coalescer.add(dx: 2, dy: 1, buttons: [])
            driver.fire()
        }

        #expect(driver.startCount == 1)
        #expect(driver.isRunning)
    }

    @Test("cancel drops queued motion and stops the driver")
    func cancelDropsPending() {
        let (coalescer, driver, reports) = makeCoalescer()

        coalescer.add(dx: 40, dy: 40, buttons: .left)
        coalescer.cancel()
        driver.fire()

        #expect(reports().isEmpty)
        #expect(!driver.isRunning)
    }

    @Test("motion keeps the button state it was made with")
    func buttonsRideAlong() {
        let (coalescer, driver, reports) = makeCoalescer()

        coalescer.add(dx: 3, dy: 0, buttons: .left)
        driver.fire()
        coalescer.add(dx: 3, dy: 0, buttons: [])
        driver.fire()

        #expect(reports().map(\.buttons) == [.left, []])
    }
}

@Suite("emitSplitMouse")
@MainActor
struct EmitSplitMouseTests {
    @Test("a fallback caller keeps the whole delta and the pressed buttons")
    func fallbackSplits() {
        var sent: [MouseReport] = []
        emitSplitMouse(dx: 200, dy: 0, buttons: .left) { sent.append($0) }

        #expect(sent.map { Int($0.dX) }.reduce(0, +) == 200)
        #expect(sent.allSatisfy { $0.buttons == .left })
    }

    @Test("a sub-count delta sends nothing rather than a zero report")
    func subCountSendsNothing() {
        var sent: [MouseReport] = []
        emitSplitMouse(dx: 0.4, dy: 0.2, buttons: []) { sent.append($0) }
        #expect(sent.isEmpty)
    }
}
