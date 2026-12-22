import Foundation
import QuartzCore

/// merges pointer deltas into one report per frame.
///
/// a congested link delivers far fewer notifications than a trackpad or a hardware
/// mouse produces events, and HIDPeripheral can only keep the newest pending report.
/// sending per event therefore loses most of a fast drag, and clamping every event to
/// `Int8` truncates slow drags to nothing. accumulating here keeps the sub-pixel
/// precision until the delta is emitted, and splits anything past the report range
/// into consecutive reports instead of clipping it.
@MainActor
final class PointerCoalescer {
    private let send: (MouseReport) -> Void
    private var pendingX: CGFloat = 0
    private var pendingY: CGFloat = 0
    private var buttons: MouseButtons = []
    private let driver: FrameDriver
    private var isDriving = false
    private var idleTicks = 0

    /// a drag pauses between strokes, and rebuilding a display link each time
    /// costs more than keeping it warm for a moment
    private let idleGraceTicks = 120

    init(driver: FrameDriver? = nil, send: @escaping (MouseReport) -> Void) {
        self.driver = driver ?? PlatformFrameDriver()
        self.send = send
    }

    var isDriverRunning: Bool {
        isDriving
    }

    func add(dx: CGFloat, dy: CGFloat, buttons: MouseButtons = []) {
        pendingX += dx
        pendingY += dy
        self.buttons = buttons
        idleTicks = 0
        if !isDriving { startDriver() }
    }

    func flush() {
        let x = Int(pendingX.rounded())
        let y = Int(pendingY.rounded())
        guard x != 0 || y != 0 else { return }
        pendingX -= CGFloat(x)
        pendingY -= CGFloat(y)
        var restX = x
        var restY = y
        repeat {
            let stepX = saturatedInt8(restX)
            let stepY = saturatedInt8(restY)
            send(MouseReport(buttons: buttons, dX: stepX, dY: stepY))
            restX -= Int(stepX)
            restY -= Int(stepY)
        } while restX != 0 || restY != 0
    }

    private func startDriver() {
        isDriving = true
        idleTicks = 0
        driver.start { [weak self] in self?.tick() }
    }

    /// drops queued motion without sending it, used when the host disconnects
    func cancel() {
        pendingX = 0
        pendingY = 0
        buttons = []
        stopDriver()
    }

    private func stopDriver() {
        isDriving = false
        driver.stop()
    }

    private func tick() {
        flush()
        // the sub-pixel remainder stays for the next move, and the driver only
        // winds down once the motion has actually stopped
        if abs(pendingX) < 1, abs(pendingY) < 1 {
            idleTicks += 1
            if idleTicks >= idleGraceTicks { stopDriver() }
        } else {
            idleTicks = 0
        }
    }
}
