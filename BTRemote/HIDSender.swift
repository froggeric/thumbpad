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
    private var transportKey: String?
    private var pointer: PointerCoalescer!

    init() {
        pointer = PointerCoalescer { [weak self] report in
            self?.send(ReportID.mouse.rawValue, report.data)
        }
    }

    /// swaps the link, draining whatever the previous one still held.
    ///
    /// the key makes this idempotent: a scene rebuild re-evaluates the input
    /// snapshot many times per drag, and flushing the coalescer on each of those
    /// would cut the pointer motion short.
    func attach(_ key: String, _ transport: @escaping (UInt8, Data) -> Void) {
        guard key != transportKey else { return }
        if self.transport != nil { pointer.flush() }
        transportKey = key
        self.transport = transport
    }

    /// the host went away, so queued motion is stale, but the link stays: the
    /// same transport is still the one to talk to when it comes back
    func dropPending() {
        pointer.cancel()
    }

    /// the transport itself changed, so the link goes with it
    func detach() {
        pointer.cancel()
        transport = nil
        transportKey = nil
    }

    /// reports handed to a transport since launch, for the diagnostics row
    private(set) var sentReports = 0

    func send(_ id: UInt8, _ data: Data) {
        transport?(id, data)
        sentReports += 1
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
