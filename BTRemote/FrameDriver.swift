import QuartzCore

/// the frame clock a coalescer emits on, kept behind a protocol so a test can
/// step frames by hand instead of waiting on a display link
@MainActor
protocol FrameDriver: AnyObject {
    func start(_ tick: @escaping @MainActor () -> Void)
    func stop()
}

#if os(iOS)
    @MainActor
    final class DisplayLinkDriver: NSObject, FrameDriver {
        private var link: CADisplayLink?
        private var tick: (@MainActor () -> Void)?

        func start(_ tick: @escaping @MainActor () -> Void) {
            guard link == nil else { return }
            self.tick = tick
            let link = CADisplayLink(target: self, selector: #selector(fire))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        func stop() {
            link?.invalidate()
            link = nil
            tick = nil
        }

        @objc private func fire() {
            tick?()
        }
    }

    typealias PlatformFrameDriver = DisplayLinkDriver
#else
    @MainActor
    final class TimerDriver: NSObject, FrameDriver {
        private var timer: Timer?
        private var tick: (@MainActor () -> Void)?

        func start(_ tick: @escaping @MainActor () -> Void) {
            guard timer == nil else { return }
            self.tick = tick
            let timer = Timer(timeInterval: 1.0 / 120, target: self, selector: #selector(fire), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        func stop() {
            timer?.invalidate()
            timer = nil
            tick = nil
        }

        @objc private func fire() {
            tick?()
        }
    }

    typealias PlatformFrameDriver = TimerDriver
#endif
