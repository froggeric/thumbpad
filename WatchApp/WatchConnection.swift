import Foundation
import WatchConnectivity

@MainActor
final class WatchConnection: NSObject, ObservableObject {
    enum Status: Equatable {
        case connecting
        case ready
        case noTarget
        case unavailable

        var title: String {
            switch self {
            case .connecting: "Connecting"
            case .ready: "Ready"
            case .noTarget: "Connect iPad"
            case .unavailable: "iPhone offline"
            }
        }

        var isAvailable: Bool {
            self == .ready || self == .noTarget
        }
    }

    @Published private(set) var status = Status.connecting

    private var session: WCSession?

    override init() {
        super.init()

        guard WCSession.isSupported() else {
            status = .unavailable
            return
        }

        let session = WCSession.default
        self.session = session
        session.delegate = self
        session.activate()
    }

    func send(_ command: WatchCommand) {
        guard let session,
              session.activationState == .activated,
              session.isReachable
        else {
            status = .unavailable
            return
        }

        session.sendMessage(command.message, replyHandler: nil, errorHandler: { [weak self] _ in
            Task { @MainActor in
                self?.status = .unavailable
            }
        })
    }

    private func updateReachability(_ isReachable: Bool) {
        status = isReachable ? .noTarget : .unavailable
    }
}

extension WatchConnection: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let isReachable = session.isReachable
        Task { @MainActor [weak self] in
            guard let self else { return }
            if error == nil, activationState == .activated {
                updateReachability(isReachable)
            } else {
                status = .unavailable
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let isReachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.updateReachability(isReachable)
        }
    }
}
