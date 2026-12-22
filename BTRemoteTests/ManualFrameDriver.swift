@testable import BTRemote
import Foundation

/// steps frames by hand, so a test does not wait on a display link
@MainActor
final class ManualFrameDriver: FrameDriver {
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var tick: (@MainActor () -> Void)?

    var isRunning: Bool {
        tick != nil
    }

    func start(_ tick: @escaping @MainActor () -> Void) {
        startCount += 1
        self.tick = tick
    }

    func stop() {
        stopCount += 1
        tick = nil
    }

    func fire() {
        tick?()
    }
}
