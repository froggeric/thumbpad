import Foundation

enum WatchCommand: String, CaseIterable, Sendable {
    case previous
    case togglePlayback
    case next
    case volumeDown
    case volumeUp

    static let messageKey = "watchCommand"

    var message: [String: String] {
        [Self.messageKey: rawValue]
    }
}
