# Changelog

This log starts where ThumbPad begins: the `nathandaven` fork of [jqssun/darwin-bt-remote](https://github.com/jqssun/darwin-bt-remote) at commit `90e07c6`, adopted as the base on 2026-12-28. The versions before that point, the tags `v0.0.1` to `v0.0.4`, are upstream's; ThumbPad has no release yet, and its builds are shared through TestFlight only.

## Unreleased

The changes made in this repository since the base, `90e07c6`. Nothing here is released.

### Added

- The ThumbPad identity. The app is named ThumbPad. Its bundle identifiers are `com.guigand.thumbpad`, `com.guigand.thumbpad.tests` and `com.guigand.thumbpad.watchkitapp`, and the Watch companion app carries the same name. Tests pin the identity and, on macOS, that the Watch app is not embedded (`BTRemoteTests/IdentityTests.swift`).
- A standalone public repository, [`froggeric/thumbpad`](https://github.com/froggeric/thumbpad), in place of a renamed fork.
- One icon system. Every icon is a case of the `Icon` enum in `BTRemote/Icon.swift` (56 icons), drawn from Material Symbols Rounded SVG files in `BTRemote/Assets.xcassets`. `scripts/fetch_icons.py` downloads them from a pinned commit of Material Symbols, together with the licence texts the app ships. The Watch targets keep SF Symbols.
- A credits screen, opened from Settings. It says who made ThumbPad and shows the licence texts bundled in `BTRemote/Licences`: ThumbPad's own AGPL-3.0, Material Symbols (Apache 2.0) and the Nordic Bluetooth Numbers Database (BSD 3-Clause).
- `scripts/check.sh`. It runs the linters (`swiftformat`, `swiftlint` in strict mode), then every test suite with one summary line each: the `BTHIDKit` package suite, and the app suite on an iOS simulator and on macOS. It refuses Apple symbol names (`systemName`, `systemImage`) in `BTRemote/` and `Shared/`, and it stops at the first failing suite.
- A privacy policy page in `www/privacy/`, published by GitHub Pages (`.github/workflows/pages.yml`) at <https://froggeric.github.io/thumbpad/privacy/>. App Store Connect asks for it.
- The design documents in `docs/superpowers`: the roadmap and its decisions, the trackpad design and the phase 1 plan.

### Changed

- The minimum iOS version is 17, up from 15 in the base. iPhone 8 and iPhone X are no longer supported.
- The existing icons are drawn through the `Icon` enum instead of SF Symbols.
- The README and the store metadata (`fastlane/metadata`, iOS and macOS) describe ThumbPad: the name "ThumbPad: Bluetooth Trackpad", the subtitle "Wireless Mouse & Keyboard", keywords, description, privacy policy URL and support URL.

### Fixed

- The D-pad chevrons point the right way (`BTRemote/DPadView.swift`).

## Inherited from the base fork

The base is the `nathandaven` fork of `jqssun/darwin-bt-remote` at `90e07c6`, 40 commits ahead of upstream at `e64cae9`. Everything below is unreleased work of that fork. ThumbPad carries it over unchanged, so it is summarised here by group.

Portable features ported from other forks:

- Trackpad gestures with per-gesture assignments, themes (system, light, dark), and press reliability with key helpers, ported from Kurisunyanyan's fork.
- Top edge crossing on iPad, with cursor speed calibration, BLE low latency and smoother cursor motion, ported from thisiskims's fork.
- App language selection and a Watch companion app, ported from yiantong35's fork.

Reliability fixes:

- Classic (HIDP) transport: a refused control reply is retried, completions are routed by connection and not by channel type, and each L2CAP channel has its own write buffer.
- Report queue and buffers: the read cursor is kept over a partial drain, the consumed prefix is compacted on every drain exit, a parked buffer is freed when the next connection starts, and queued motion is dropped before any control report.
- Direct input: the button state is carried through motion, the fractional remainder is kept, and the transport is attached once per transport choice.
- Logging: BLE drops are logged where they happen, and a host that stops draining reports is logged.

Performance:

- Pointer motion stays responsive on busy links: one ordered report queue per link, a pointer coalescer owned outside the view tree, pointer work kept off the main thread's hot path, and a frame driver kept warm between drags.

Tests and CI:

- Tests cover coalescing, transport attach and queue overflow. The developer settings show queue counters.
- CI builds the app once, zips it before upload and publishes from one workflow. Both test suites run before a release build and before a tag release. Swift tooling is pinned with mise, local builds work outside Xcode Cloud, and a piped step that fails fails the build.
