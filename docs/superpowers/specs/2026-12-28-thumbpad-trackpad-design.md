# ThumbPad: full-screen trackpad (phase 2)

Date: 2026-12-28. Status: reviewed by the user on 2026-12-28, with no change requested. Its plan is written after phase 1.
Depends on phase 1 in `2026-12-28-thumbpad-roadmap.md`.

## Purpose

The user's most important feature: on iPhone, a full-screen trackpad with full functionality, black to save battery on OLED screens. Today the trackpad is a panel on the keyboard screen, below the keys in portrait and beside them in landscape (`BTRemote/KeyboardView.swift:37`). That gives the thumb a cramped surface and costs the keyboard the same space.

## Scope

In scope: screen structure, the surface, the input pipeline with per-host translation, the related settings, failure handling and accessibility.

Out of scope: the gamepad (phase 4); the Windows Precision Touchpad and Apple native gesture protocols (phase 3 spikes); idle-loss monitoring and session restart (phase 3); the keyboard redesign (phase 5); layouts specific to iPad or Mac.

## Starting point (verified in the base)

- Three bottom tabs: Setup, Remote and Settings (`BTRemote/ContentView.swift:27`). Keyboard and media remote share the Remote tab behind an ellipsis menu (`BTRemote/RemoteTabView.swift:42`).
- The trackpad panel is a touch surface, a scroll-button column and three mouse buttons (`BTRemote/TrackpadPanel.swift:17`).
- UIKit recognisers call back into the panel, which calls Bluetooth directly (`BTRemote/TouchpadView.swift:182`). Shortcuts are hard-coded for Mac (`BTRemote/TrackpadGestureAction.swift:60`).
- Pointer motion comes from a pan recogniser (`BTRemote/TouchpadView.swift:40`). Scrolling is vertical only; the mouse report carries X, Y and wheel (`BTRemote/Combo.swift:106`).
- Double-tap drag starts a stroke that begins within 0.28 s and 30 points of the last tap (`BTRemote/TouchpadView.swift:190`).
- `HIDSender` and `PointerCoalescer` merge motion into one report per frame (`BTRemote/PointerCoalescer.swift:4`).
- Nothing keeps the screen awake: the app has no idle-timer handling.
- Nothing releases held buttons or keys when the app leaves the foreground.
- One multi-platform target builds the same sources for iOS and macOS (`project.yml`).

## 1. Screens and navigation

iPhone and iPad get four screens and no tab bar. The Mac target is unchanged in this phase, so new files compile for iOS only (`#if os(iOS)`).

| Screen | Content |
|---|---|
| Trackpad | The full-screen surface. The app opens here at launch |
| Keyboard | Text field and keys. The trackpad panel is removed and the keys take its space. The live-typing toggle moves to the keyboard toolbar |
| Remote | The existing media remote, unchanged |
| Settings | Existing settings regrouped, plus Connection (section 4) |

- **Switcher.** A small dim icon (`apps`) in the bottom-leading corner, just above the home-indicator zone, opens a black bar along the bottom edge that lists the screens as icons: `trackpad_input`, `keyboard`, `tv_remote`, `settings`. Gamepad joins in phase 4.
- **The bar exists only while open.** Choosing an item switches the screen and closes it; tapping anywhere else closes it. Tracking is paused while it is open. With Reduce Motion on, it fades instead of sliding.
- **Corners mirror** for left-handed use (Display setting).
- **Other screens** carry the same switcher icon in the leading corner of their navigation bar and open the same bar.
- **Pairing** is a full-screen sheet, opened from the "not connected" message and from Settings. It is no longer a tab.
- **No tab jump on connect.** Every control screen shows the existing "not connected" message with a Connect button until a host attaches.

## 2. The surface

**Canvas.** True black, edge to edge. Nothing is on it by default except two dim icons in the bottom corners, each with a 44-point target.

| Corner (right-handed default) | Icon | Action |
|---|---|---|
| Leading (bottom-left) | `apps` | Opens the switcher |
| Trailing (bottom-right) | `mouse` | Shows or hides the button strip |

**Button strip, off by default.** One row of hold buttons above the bottom safe area. A hold button is pressed while touched and released when the touch ends.

| Icon | Meaning |
|---|---|
| `left_click`, `mouse`, `right_click` | Left, middle and right button |
| `arrow_upward`, `arrow_downward` | Scroll up or down, as the base's scroll buttons do today |
| `mouse_lock`, `mouse_lock_off` | Drag lock on, drag lock off |

**Gestures.** The recognisers the base already tunes carry over to the full surface.

| Fingers | Gesture | Result |
|---|---|---|
| One | Move | Moves the pointer |
| One | Tap | Left click |
| One | Double-tap, then a stroke within 0.28 s and 30 points | Drag with the left button held for that stroke |
| Two | Pan | Scrolls, horizontally and vertically |
| Two | Tap | Right click |
| Three | Tap | Middle click |
| Three or four | Swipe up, down, left, right | The action assigned in Settings |
| Two | Pinch | Zoom, or the assigned action |
| Two | Rotate | The assigned action |

**Drag lock.** Engaging it from the strip holds the left button. A one-finger tap or the lock button releases it.

**Edges.** The pull-down from the top and the home swipe from the bottom keep working, so the user can always leave the app. The app asks iOS to let its tracking win when a drag starts near the top or bottom edge. This reduces accidental app switching and cannot eliminate it.

**Keep-awake.** The screen stays on while a host is connected, the app is in front and the Display setting is on. The setting defaults to on.

**No host connected.** The surface is replaced by the existing "not connected" message with a Connect button and returns by itself when a host connects.

**First-run hints.** Four dim icons with one short line each: `touch_app` tap, `swipe_up_alt` two-finger scroll, `right_click` two-finger right click, `drag_click` double-tap drag. Each hint disappears once its gesture has been performed three times.

**Haptics.** A light tap on every click, and a distinct pulse when drag lock engages or releases. A Trackpad setting turns haptics off.

## 3. Input pipeline and translation

```
touch → contact stream → recognisers → events → translator → send path
 new        new           kept        new      new         kept
```

**Capture.** The full-screen view forwards every touch sample, including iOS's intermediate samples (up to 120 per second on iPhone), as a contact with position and timestamp. Pointer motion is computed from this stream, and the pan recogniser for motion is removed. Motion starts after 6 points of travel, one constant to tune on device, so a tap does not nudge the pointer.

**Recognition.** The existing recognisers stay for taps, pinch, rotation and swipes. They stop calling Bluetooth and emit `TrackpadEvent` values: move, tap with finger count, scroll, pinch, rotate, swipe with finger count and direction, drag start, drag end, drag lock. The hard-wired pinch and rotate logic leaves `BTRemote/TrackpadPanel.swift`.

**Scroll and zoom rules.**

- A two-finger pan accumulates x and y in points. Each axis emits one wheel step per `scrollStep / scrollSensitivity` points, the base's existing step. Natural scrolling inverts both axes. Pinch and rotation suppress scrolling, with today's 150 ms grace after they end.
- A pinch emits one zoom step when its scale changes by more than 4% (today's threshold). A rotation emits when it turns more than 0.25 radians (today's threshold).
- Pinch to zoom follows the host profile: Cmd + and − on Mac, Ctrl+wheel elsewhere.

**Translation.** A `TrackpadTranslator` turns events into `HIDInput` calls using the settings and a host profile. `MouseKeyboardTranslator` ships now and serves every host. The Precision Touchpad and Apple-native translators plug in later and read the same contact stream.

**Host profiles.** One host type, chosen in Settings. It supplies the shortcut behind each assignable action.

| Action | Mac (Apple's defaults) | Windows 11 |
|---|---|---|
| See all windows | Ctrl+Up | Win+Tab |
| Switch app | Cmd+Tab | Alt+Tab |
| Search | Cmd+Space | Win+S |
| Notifications | As in the base today | Win+N |
| Screenshot | Cmd+Shift+3 | Win+Shift+S |
| Next and previous desktop | Ctrl+Right and Ctrl+Left | Win+Ctrl+Right and Win+Ctrl+Left |

- **TV box:** media keys (Home, Back, Menu, Search). Actions without a media key do nothing.
- **Linux:** defaults target GNOME on Ubuntu. Each shortcut is confirmed on a live system during implementation. Any that cannot be confirmed ships as "none" rather than a guess.
- **Rotate:** the profile supplies the combo. Mac keeps the base's combos and the other profiles default to none. Always reassignable.
- Stored gesture assignments keep their keys. Action names become host-neutral.

**Send path.** Unchanged. `HIDSender` and `PointerCoalescer` merge motion into one report per frame, keep sub-pixel motion and split deltas beyond ±127. A button or key change flushes pending motion first.

**Bluetooth-level changes.**

- Horizontal scroll: mouse report 1 gains AC Pan, one 8-bit relative field after Wheel, as Aezefla's fork does. The classic SDP record uses the same report map, so it follows.
- Android TV visibility: the advertisement carries a keyboard appearance, as isnotnick's fork does, because that fork found Android TV lists only such devices. It relies on an undocumented key and keeps a fallback if iOS rejects it. Confirm on the user's box first, and skip the change if the box lists the device without it.

## 4. Settings, failure handling, accessibility

**Settings.** Existing settings keep their stored keys. Advanced (developer mode, diagnostics, reset) stays at the bottom unchanged.

| Group | Rows | Status |
|---|---|---|
| Connection | Host type; Connect, which opens the pairing sheet | Both rows are new |
| Trackpad | Pointer speed; scroll speed; natural scrolling; double-tap drag; gesture assignments; button strip on by default; haptics | First five exist; last two are new |
| Display | Theme; keep screen on; left-handed layout | Theme exists; two are new. The trackpad stays black in every theme |
| Language | App language | Exists |
| About | Version; guide; credits and licences; source link | Credits and source link are new |

Each row is an icon plus a short label. A toggle or slider with only an icon forces guessing, and a misread setting changes behaviour without the user noticing. On the surface an icon's effect is immediate, so there icon-only is safe.

**Failure handling.**

| Situation | Behaviour |
|---|---|
| No host connected | "Not connected" with a Connect button. Returns by itself on connect |
| Host drops mid-use | The same message at once. The base's reconnection logic restores the link without action |
| Bluetooth off or permission denied | A message with a button that opens iOS Settings |
| App leaves the foreground with a button, key or drag lock held | Everything is released first. This is new |
| A stroke is cancelled by a system gesture | The drag ends, as today |
| Host stops accepting reports | Pointer reports merge rather than queue up. Queue counters stay in diagnostics |

**Accessibility.**

- Every icon-only control has a spoken label and a 44-point target.
- The surface accepts direct touches with VoiceOver on, so the pointer stays usable. The strip and the switcher are ordinary accessible buttons.
- Reduce Motion replaces the switcher's slide with a fade. Increase Contrast brightens the dim icons.
- Hints and messages follow Dynamic Type. New strings go through the existing localisation catalogue, English first.

## Components

Task tools were unavailable when this was written, so this table is the task list for the implementation plan.

| Component | Responsibility | Files |
|---|---|---|
| Root screens | Four screens, switcher bar, pairing sheet | Create `BTRemote/RootView.swift`, `BTRemote/SwitcherBar.swift`. Modify `BTRemote/ContentView.swift` (iOS branch) |
| Trackpad screen | Canvas, corner icons, strip, hints, not-connected state, keep-awake | Create `BTRemote/Trackpad/TrackpadScreen.swift` |
| Touch capture | Contact stream and recognisers | Create `BTRemote/Trackpad/TouchCaptureView.swift`, `BTRemote/Trackpad/ContactStream.swift`. `BTRemote/TouchpadView.swift` and `BTRemote/TrackpadPanel.swift` remain for the Mac target |
| Events and translator | `TrackpadEvent`, translator protocol, mouse-and-keyboard translator, drag state machine | Create `BTRemote/Trackpad/TrackpadEvent.swift`, `BTRemote/Trackpad/TrackpadTranslator.swift` |
| Host profiles | Host type and default shortcuts | Create `BTRemote/Trackpad/HostProfile.swift`. Modify `BTRemote/TrackpadGestureAction.swift`, `BTRemote/TrackpadGestureSettingsView.swift` |
| Horizontal scroll | AC Pan in the mouse report | Modify `BTRemote/Combo.swift`, `BTRemote/HIDReports.swift` |
| Android TV visibility | Keyboard appearance in the advertisement | Modify `BTHIDKit/Sources/BTHIDKit/HIDProfile.swift`, `BTHIDKit/Sources/BTHIDKit/LowEnergy/GATT.swift`, `BTHIDKit/Sources/BTHIDKit/LowEnergy/HIDPeripheral.swift` |
| Keyboard screen | Panel removed, toggle moved | Modify `BTRemote/KeyboardView.swift` |
| Settings | Groups and new rows | Modify `BTRemote/SettingsView.swift`, `BTRemote/AppSettings.swift` |
| Release on background | Releases buttons, keys and drag lock | Create `BTRemote/Trackpad/InputReleasePolicy.swift`. Hook into `BTRemote/BTRemoteApp.swift` |
| Localisation | New strings | Modify `BTRemote/L10n.swift`, `BTRemote/Localizable.xcstrings` |

## Testing and verification

**Unit tests**, in Swift Testing, alongside the base's 34 tests:

- `MouseKeyboardTranslatorTests`: each gesture against each host profile.
- `ScrollAccumulatorTests`: both axes, step size, inversion, suppression during pinch.
- `DragStateTests`: double-tap drag, drag lock, hold buttons, release.
- `PointerTrackerTests`: travel threshold, sub-pixel accumulation, splitting of fast strokes.
- `HostProfileTests`: every assignable action resolves on every profile.
- `MouseReportTests`: the AC Pan byte in the report layout.
- `InputReleasePolicyTests`: a scene phase change releases everything.

Commands, run by one verification script that prints one tally line per suite:

- `swift test --package-path BTHIDKit`
- `xcodebuild test -scheme BTRemote -destination '<installed iPhone simulator>'`. `scripts/check.sh` runs this suite on an iOS simulator and on macOS; `.github/workflows/build.yml` runs it on macOS only.

**On-device acceptance**, on a real iPhone against a Mac, a Windows 11 PC and the user's Android TV box:

- connect, and every gesture in the table;
- horizontal scroll and drag lock;
- keep-awake over the auto-lock interval;
- drags starting near the top and bottom edges;
- backgrounding mid-drag, with nothing left held on the host;
- a host previously paired to the upstream app, to confirm the new report layout is picked up.

**Performance.** Signposts measure touch sample to report queued. Target: 95% within one frame (17 ms) in debug builds. A steady drag emits one report per frame with no drops on a good link, read from the existing queue counters.

**Audits.** Design review with the apple-design skill and an accessibility audit with Xcode's Accessibility Inspector, before the TestFlight build.

## Risks

| Risk | Handling |
|---|---|
| System edge gestures capture drags that start near the top or bottom | Defer system gestures on those edges while tracking, and confirm on device. The home swipe is never fully suppressed |
| Raw touch capture fights the recognisers | Only the motion pan is removed; the rest keep their delegates. Unit tests cover state, device tests cover feel |
| A host keeps the old report layout | The Service Changed indication is already in the base. Covered by the device checklist |
| VoiceOver intercepts surface touches | Direct-interaction trait, plus a manual VoiceOver pass |
| New strings lack translations | English source, with fallback for missing translations. Translation pass in phase 6 |
