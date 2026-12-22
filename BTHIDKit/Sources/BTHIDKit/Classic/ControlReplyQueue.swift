import Foundation

/// replies waiting for the control channel, kept in the order they were asked for.
///
/// every host request needs its own answer, so unlike motion these cannot merge,
/// and a newer reply must never replace one that has not gone out yet.
public struct ControlReplyQueue {
    public struct Reply: Equatable {
        public var header: UInt8
        public var payload: Data

        public init(header: UInt8, payload: Data) {
            self.header = header
            self.payload = payload
        }
    }

    private var pending: [Reply] = []

    public init() {}

    public var isEmpty: Bool {
        pending.isEmpty
    }

    public var count: Int {
        pending.count
    }

    public mutating func append(_ reply: Reply) {
        pending.append(reply)
    }

    /// used when a write fails, so the answer goes out on the next attempt
    public mutating func prepend(_ reply: Reply) {
        pending.insert(reply, at: 0)
    }

    public mutating func next() -> Reply? {
        guard !pending.isEmpty else { return nil }
        return pending.removeFirst()
    }

    public mutating func removeAll() {
        pending.removeAll()
    }
}
