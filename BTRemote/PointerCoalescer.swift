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
    private var isDriving = false

    #if os(iOS)
        private var displayLink: CADisplayLink?
    #else
        private var timer: Timer?
    #endif

    init(send: @escaping (MouseReport) -> Void) {
        self.send = send
    }

    func add(dx: CGFloat, dy: CGFloat, buttons: MouseButtons = []) {
        pendingX += dx
        pendingY += dy
        self.buttons = buttons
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
            let stepX = Int8(clamping: restX)
            let stepY = Int8(clamping: restY)
            send(MouseReport(buttons: buttons, dX: stepX, dY: stepY))
            restX -= Int(stepX)
            restY -= Int(stepY)
        } while restX != 0 || restY != 0
    }

    private func startDriver() {
        isDriving = true
        #if os(iOS)
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            displayLink = link
        #else
            let timer = Timer(timeInterval: 1.0 / 120, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        #endif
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
        #if os(iOS)
            displayLink?.invalidate()
            displayLink = nil
        #else
            timer?.invalidate()
            timer = nil
        #endif
    }

    @objc private func tick() {
        flush()
        // stop between frames but keep the sub-pixel remainder for the next move
        if abs(pendingX) < 1, abs(pendingY) < 1 {
            stopDriver()
        }
    }
}
