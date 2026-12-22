import SwiftUI

struct TrackpadPanel: View {
    let hid: HIDInput

    @AppStorage(AppSettings.touchpadSensitivityKey) private var touchpadSensitivity = AppSettings.defaultPointerSensitivity
    @AppStorage(AppSettings.scrollSensitivityKey) private var scrollSensitivity = AppSettings.defaultScrollSensitivity
    @AppStorage(AppSettings.invertScrollKey) private var invertScroll = false
    @AppStorage(AppSettings.doubleTapDragKey) private var doubleTapDrag = true
    @AppStorage(AppSettings.pinchGestureActionKey) private var pinchActionRaw = TrackpadGestureAction.zoom.rawValue
    @AppStorage(AppSettings.rotationGestureActionKey) private var rotateActionRaw = TrackpadGestureAction.rotateRight.rawValue
    @State private var activeButtons: MouseButtons = []
    #if os(macOS)
        @StateObject private var drag = DragTranslation()
    #endif

    var body: some View {
        VStack(spacing: cellGap) {
            HStack(spacing: cellGap) {
                surface
                scrollColumn.frame(width: 46)
            }
            .frame(maxHeight: .infinity)
            mouseButtonsRow.frame(height: 52)
        }
    }

    private var surface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(groupFill)
            #if os(iOS)
                TouchpadView(
                    moveSensitivity: touchpadSensitivity,
                    scrollSensitivity: scrollSensitivity,
                    invertScroll: invertScroll,
                    doubleTapDragEnabled: doubleTapDrag,
                    onMove: { dx, dy, isDragging in
                        var buttons = activeButtons
                        if isDragging {
                            buttons.insert(.left)
                        }
                        hid.move(dx: dx, dy: dy, buttons: buttons)
                    },
                    onScroll: { hid.scroll($0) },
                    onLeftClick: { Haptics.tap(); hid.click(.left) },
                    onRightClick: { Haptics.tap(); hid.click(.right) },
                    onDragEnd: {
                        hid.flushPointer()
                        hid.sendMouse(MouseReport(buttons: activeButtons))
                    },
                    onGestureAction: { action in
                        action.execute(hid: hid)
                    },
                    onZoom: { delta in
                        handlePinchZoom(delta: delta)
                    },
                    onRotate: { delta in
                        handleRotation(delta: delta)
                    }
                )
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(macOS)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let dx = (value.translation.width - drag.previous.width) * touchpadSensitivity
                        let dy = (value.translation.height - drag.previous.height) * touchpadSensitivity
                        drag.previous = value.translation
                        hid.move(dx: dx, dy: dy, buttons: activeButtons)
                    }
                    .onEnded { _ in
                        drag.previous = .zero
                        hid.flushPointer()
                        hid.sendMouse(MouseReport(buttons: activeButtons))
                    }
            )
        #endif
    }

    private func handlePinchZoom(delta: CGFloat) {
        let action = TrackpadGestureAction(rawValue: pinchActionRaw) ?? .zoom
        if action == .zoom {
            let key: Keycode = delta > 0 ? .equal : .minus
            hid.tap(key, modifiers: .leftGUI)
        } else {
            action.execute(hid: hid)
        }
    }

    private func handleRotation(delta: CGFloat) {
        let action = TrackpadGestureAction(rawValue: rotateActionRaw)
        if action == .rotateRight || action == .rotateLeft || action == nil {
            if delta > 0 {
                TrackpadGestureAction.rotateRight.execute(hid: hid)
            } else {
                TrackpadGestureAction.rotateLeft.execute(hid: hid)
            }
        } else {
            action?.execute(hid: hid)
        }
    }

    private var scrollAmount: Int8 {
        max(1, HIDInput.clamp(CGFloat(3 * scrollSensitivity)))
    }

    private var scrollColumn: some View {
        VStack(spacing: cellGap) {
            scrollButton("arrow.up", L10n.Mouse.wheelUp, scrollAmount)
            scrollButton("arrow.down", L10n.Mouse.wheelDown, -scrollAmount)
        }
    }

    private var mouseButtonsRow: some View {
        HStack(spacing: cellGap) {
            mouseButton(.left, L10n.Mouse.leftButton)
            mouseButton(.middle, L10n.Mouse.middleButton)
            mouseButton(.right, L10n.Mouse.rightButton)
        }
    }

    private func mouseButton(_ button: MouseButtons, _ label: LocalizedStringKey) -> some View {
        HoldButton(
            onPress: {
                activeButtons.insert(button)
                hid.sendMouse(MouseReport(buttons: activeButtons))
            },
            onRelease: {
                activeButtons.remove(button)
                hid.sendMouse(MouseReport(buttons: activeButtons))
            },
            background: { RoundedRectangle(cornerRadius: 12).fill(groupFill) },
            label: { Color.clear }
        )
        .accessibilityLabel(label)
    }

    private func scrollButton(_ icon: String, _ label: LocalizedStringKey, _ wheel: Int8) -> some View {
        HoldButton(
            onPress: { hid.scroll(wheel) },
            onRelease: {},
            background: { RoundedRectangle(cornerRadius: 12).fill(groupFill) },
            label: { Image(systemName: icon).font(.body) }
        )
        .accessibilityLabel(label)
    }
}

#if os(macOS)
    /// keeps the running translation off SwiftUI state, so a drag does not
    /// invalidate the view on every movement event
    @MainActor
    final class DragTranslation: ObservableObject {
        var previous: CGSize = .zero
    }
#endif
