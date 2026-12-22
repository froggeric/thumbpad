import BTHIDKit
import Foundation
import SwiftUI

/// owns the pointer coalescer for the app's lifetime.
///
/// hidInput is a value snapshot rebuilt on every view update, so a coalescer
/// stored inside it would be replaced mid-drag and leave a timer behind. this
/// keeps one coalescer, one frame driver and one transport across all of them.
@MainActor
final class HIDSender: ObservableObject {
    private var transport: ((UInt8, Data) -> Void)?
    private var pointer: PointerCoalescer!

    init() {
        pointer = PointerCoalescer { [weak self] report in
            self?.send(ReportID.mouse.rawValue, report.data)
        }
    }

    /// swaps the link, draining whatever the previous one still held
    func attach(_ transport: @escaping (UInt8, Data) -> Void) {
        if self.transport != nil { pointer.flush() }
        self.transport = transport
    }

    /// the host went away, so queued motion is stale
    func detach() {
        pointer.cancel()
        transport = nil
    }

    func send(_ id: UInt8, _ data: Data) {
        transport?(id, data)
    }

    func sendMouse(_ report: MouseReport) {
        send(ReportID.mouse.rawValue, report.data)
    }

    func move(dx: CGFloat, dy: CGFloat, buttons: MouseButtons) {
        pointer.add(dx: dx, dy: dy, buttons: buttons)
    }

    func flush() {
        pointer.flush()
    }
}
