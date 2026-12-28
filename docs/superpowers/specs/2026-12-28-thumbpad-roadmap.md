# ThumbPad: roadmap and decisions

Date: 2026-12-28. Status: reviewed by the user on 2026-12-28, with no change requested. Phase 1, planned in `docs/superpowers/plans/2026-12-28-thumbpad-phase-1-foundation.md`, was implemented on 2026-12-28 and merged into `main` at `70da4b4`.

## Purpose

Turn a fork of `jqssun/darwin-bt-remote` into **ThumbPad**, a free iPhone app on the App Store. The flagship is a full-screen, true-black Bluetooth trackpad; the second feature is a full-screen gamepad. The goal is the best remote app for iPhone: the fork network's best ideas integrated, an Apple-standard visual redesign, and a name chosen for App Store and web search.

## Decisions

| Topic | Decision | Why |
|---|---|---|
| Name | **ThumbPad**. Store title "ThumbPad: Bluetooth Trackpad" (28 of 30 characters) | Unclaimed in a US store search and with few GitHub collisions. PocketPad, SwipePad, LinkPad, PadDeck and PocketTrackpad are taken by competitors. App Store Connect is the final check |
| Base code | The `nathandaven` fork, head `90e07c6` (40 commits ahead of upstream, 0 behind) | It already ports Kurisunyanyan's gestures and themes, thisiskims's edge crossing and yiantong35's localisation and Watch app, and adds the pointer coalescer, frame driver, one ordered report queue per link and 34 tests |
| Hosts | Mac; Windows and Linux PCs; Android TV, consoles, retro boxes | The user's targets. All of them accept a generic Bluetooth gamepad |
| Distribution | App Store Connect and TestFlight for testing. Public release only once the user confirms licensing is settled | Upstream's README calls App Store distribution without an explicit commercial license copyright infringement |
| Licence | AGPL-3.0-only, source published | Inherited from upstream |
| Platforms | iPhone first. iPad keeps working. Mac and Watch targets keep building but are not the focus | Stated goal |
| Minimum iOS | 17 | Replaces the deprecated `NavigationView`. Drops iPhone 8 and X |
| Icons | Material Symbols, Rounded style | Coverage check below |
| Trackpad gestures | Staged hybrid: recognise once, translate per host | See the trackpad design |
| Price | Free, no ads, no in-app purchases | Stated goal |

## What the base already has (checked in the code)

- Gesture engine with per-gesture assignments: `BTRemote/TouchpadView.swift`, `BTRemote/TrackpadGestureAction.swift`, `BTRemote/TrackpadGestureSettingsView.swift`.
- Latency work: `BTRemote/HIDSender.swift`, `BTRemote/PointerCoalescer.swift`, `BTRemote/FrameDriver.swift`, and the Bluetooth transport in `BTHIDKit`.
- 34 tests in Swift Testing, in `BTRemoteTests` and `BTHIDKit/Tests`.
- GATT Service Changed cycling for bonded reconnection: `BTHIDKit/Sources/BTHIDKit/LowEnergy/HIDPeripheral.swift`.
- Background modes `bluetooth-peripheral` and `bluetooth-central`: `BTRemote/Info.plist`.
- Themes (system, light, dark) and app language selection.

## What to integrate

| Tier | Take | From | Phase |
|---|---|---|---|
| 1 | Full keyboard with iOS-style portrait rows | Kurisunyanyan | 5 |
| 2 | Android TV keyboard appearance in the advertisement. It relies on an undocumented key and needs a fallback | isnotnick | 2, after confirming on the user's box |
| 2 | Connection recovery: idle-loss monitoring, advertising recovery, restart session. Re-implement, because the fork is rebranded | PocketMouse | 3 |
| 2 | Horizontal scroll: an AC Pan byte in the mouse report | Aezefla | 2 |
| 2 | Key-release loss fix | Aezefla | 3 |
| 3 | Paste-and-type with human-paced typing | LiLeoH, AdavallyLokeshReddy | 6 |

Do not integrate:

- Silent-audio keep-alive. The `bluetooth-peripheral` background mode already keeps the remote alive, and silent audio risks App Review guideline 2.5.4.
- mingww64's reconnection fix. Upstream already has it.
- PocketMouse's RGB and beach themes. Cosmetic.

## Icon system

- **Library: Material Symbols** (4,157 icons, Apache-2.0). Checked against Bootstrap Icons v1.13.2 (2,078 icons, MIT). Bootstrap has no trackpad, remote-control or gesture icons and no Ctrl, Tab or Return glyphs; 29 of the 42 names this app needs were missing. Material has 181 of the 186 foreseen names, and the other five have substitutes in the set.
- **Style: Rounded.** One export setting. Outlined and Sharp use the same names.
- **Integration.** Static SVG files in the asset catalog and one `Icon` enum that maps every icon to a name, rendered as templates so icons take the tint. No third-party runtime dependency. Works for the Mac target.
- **Rule.** Icon-only wherever an icon carries the meaning, and each such control keeps a spoken label and a 44-point target. Settings rows are an icon plus a short label.
- **System controls keep system icons.** Alerts, the keyboard and the share sheet draw their own.
- **Migration.** The roughly 40 Apple icons the base draws today move to the same enum with one script.
- **Credit.** The Apache-2.0 notice goes on the credits screen.

## Repository, identity and listing

- **New standalone repository `thumbpad`, public from the first push.** The user confirmed the name and chose a public repository on 2026-12-28. GitHub repository search hides forks: the upstream name returns 2 results by default and 37 with forks included. A renamed fork would stay invisible, which defeats the search goal.
- **The old identity appears in 17 files plus `BTRemote/Localizable.xcstrings`:** `project.yml`, `README.md`, `BTRemote/Info.plist`, `BTRemote/InfoPlist.xcstrings`, `BTRemote/AppSettings.swift`, `fastlane/Appfile`, four `fastlane/metadata` files, four Watch files and three `.github` files.
- **Rename what users and the store see:** display name, bundle identifiers, repository, README, store metadata and Watch app names. Leave Swift type and folder names alone, so the diff from the base stays small and upstream fixes remain mergeable.
- **Bundle identifiers:** `com.guigand.thumbpad`, `.tests` and `.watchkitapp`, as the user confirmed on 2026-12-28.
- **Listing:** title "ThumbPad: Bluetooth Trackpad", subtitle "Wireless Mouse & Keyboard". Proposed keywords (77 characters): `remote,touchpad,pointer,media,presenter,clicker,hid,pc,mac,tv,mousepad,slides`. Add `gamepad` and `controller` only after the gamepad ships.
- **App Store Connect needs a privacy policy URL and a support URL:** a GitHub Pages site in the repository, and the repository's issues page.

## Phases

Each feature phase gets its own spec, then an implementation plan, then a build.

| # | Phase | Exit criterion |
|---|---|---|
| 1 | Foundation (scope below) | A build installs on a device and on TestFlight; repository, name, icons and credits are in place |
| 2 | Full-screen trackpad (own spec) | The device acceptance checklist passes on Mac, Windows and the Android TV box |
| 3 | Reliability: connection recovery, key-release fix; on-device spikes for Windows Precision Touchpad and Apple native gestures | Each spike ends in a go or no-go with evidence |
| 4 | Gamepad: report descriptor and full-screen dual-stick layout (own spec) | Works on Windows, Android TV and an emulator on Mac |
| 5 | Redesign of keyboard, media remote, pairing, settings and app icon with the apple-design skill; port the full keyboard | Design and accessibility audit passes |
| 6 | Extras: paste-and-type, store listing text and screenshots | Listing complete |
| 7 | TestFlight, then release | Public release after the user confirms licensing |

## Phase 1 scope

1. Adopt the base: add `nathandaven` as a remote and set `main` to `90e07c6`. The fork has no commits of its own.
2. Create the standalone repository and push the full history.
3. Raise the iOS deployment target to 17 in `project.yml`.
4. Add the icon system and migrate the existing icon call sites.
5. Apply the renames listed above.
6. Add the credits screen.
7. Point `fastlane/Appfile` at the new identifiers and the Team ID. `fastlane/Fastfile` reads them from `Appfile`, and `ci_scripts` holds none, so both stay as they are. Keep the existing test step in `.github/workflows/build.yml`.
8. Create the App Store Connect record and the GitHub Pages privacy policy.

## Waiting on user

- The licensing arrangement with the upstream author.
- Devices for phase 2 testing: an iPhone, a Mac, a Windows 11 PC and an Android TV box.
