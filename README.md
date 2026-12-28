# ThumbPad

[![license](https://img.shields.io/badge/License-AGPLv3-blue.svg)](LICENSE)
[![release](https://img.shields.io/github/v/release/froggeric/thumbpad)](https://github.com/froggeric/thumbpad/releases)

**ThumbPad** is a free, open-source app that turns an iPhone into a Bluetooth trackpad, keyboard and media remote for a Mac, a Windows or Linux PC, an Android TV box, a console or a retro box. Nothing is installed on the host: the phone presents itself as a standard [Bluetooth HID](https://www.bluetooth.com/specifications/specs/hid-service-specification/) device, so it works with anything that accepts Bluetooth keyboards and mice.

ThumbPad is built on [BT Remote](https://github.com/jqssun/darwin-bt-remote) by jqssun and carries work from that project's forks, including [nathandaven's](https://github.com/nathandaven/darwin-bt-remote).

## Status

In development. Phase 1 (the rename, the icon system and the credits screen) is merged into `main` and not released. Builds are shared through TestFlight; there is no store listing yet.

## Compatibility

- As the controller: iOS 17 and later (iPhone and iPad), macOS 13 and later, watchOS 10 and later for the companion app
- As the host: Android 4 and later, including Android TV, Google TV and Fire OS; ChromeOS; iOS 13 and later; tvOS 9.2 and later; macOS 10.3 and later; Linux 2.6 and later; SteamOS; Windows XP Service Pack 2 and later

## Implementation

Two HID backends, picked per platform:

| backend | profile | platform | path | description |
|---|---|---|---|---|
| Bluetooth Classic | HID Profile | macOS | [`BTHIDKit/Classic`](BTHIDKit/Sources/BTHIDKit/Classic) | IOBluetooth SDP record with L2CAP control and interrupt channels |
| Bluetooth Low Energy | HID over GATT Profile | macOS, iOS | [`BTHIDKit/LowEnergy`](BTHIDKit/Sources/BTHIDKit/LowEnergy) | CoreBluetooth peripheral exposing the HID service |

Both emit the same report descriptors, for the mouse (relative, with a scroll wheel), the keyboard (with LED output reports), consumer control (multimedia keys) and system control (power and sleep).

## Development

- Requirements: Xcode, and `brew install xcodegen swiftformat swiftlint`
- `scripts/check.sh` runs the linters and every test suite: the package suite, and the app suite on an iOS simulator and on macOS. It refuses Apple symbol names in `BTRemote/` and `Shared/`, and it stops at the first failing suite
- `build.sh` makes release builds
- `python3 scripts/fetch_icons.py` downloads the Material Symbols icons named in `BTRemote/Icon.swift`, with the licence texts in `BTRemote/Licences`
- `ci_scripts/ci_post_clone.sh` generates `BTRemote.xcodeproj`, which is not committed

The Bluetooth stack was written by working around a list of undocumented platform behaviours. Changing the GATT layout or the SDP record is likely to break pairing or bonding, on some hosts only. The constraints, as the upstream project states them:

### iOS (HOGP)

- iOS exposes no HID device role, so the full HOGP GATT tree must be constructed by hand in `CBPeripheralManager`, and the existing layout of services, characteristics and descriptors must be kept for pairing and input streaming to keep working
- SIG UUIDs must be declared with the full 128-bit canonical string, since the 16-bit short form is rejected as system reserved
- `.extendedProperties` must not be set on Protocol Mode, Boot Keyboard Output or Output Report characteristics: it appends a descriptor that changes the GATT layout and breaks the host's HID binding
- Hosts may stall after subscribing until a baseline input report is pushed, so a first report on subscribe is required
- Encryption and bonding are mandatory, and a stale bond on either side causes teardowns that only a full re-pair clears

### macOS (HIDP)

- `bluetoothd` binds the HID L2CAP ports at startup and is always the HID host, so the stack can only open outbound connections and never listen
- `bluetoothd` looks up the peer's SDP HID record on every inbound attempt; Windows hosts expose none, so the daemon resets the connection
- `bluetoothd` withdraws competing outbound L2CAP channels, which Windows shows as the outbound open failing with "No Resources Available"
- `bluetoothd` cannot be put into the device role by any SDP attribute or IOBluetooth flag, so in HIDP mode it only reaches stacks that accept device-initiated connections: Android

## Changelog

[CHANGELOG.md](CHANGELOG.md) lists the changes since the base fork and separates ThumbPad's own work from what that fork already carried.
The tagged versions before that point are upstream's.

## Licence

ThumbPad is distributed under the [AGPL-3.0-only](LICENSE), the licence of its upstream project. The upstream author's licence notice applies to that code and is reproduced here:

> AGPL-3.0-only. Commercial license is available upon request.
>
> Bundling this software into closed-source commercial applications, proprietary products, or App Store distributions without an explicit commercial license is copyright infringement.

Icons are [Material Symbols](https://github.com/google/material-design-icons) by Google, under the Apache License 2.0. Bluetooth and company names come from the [Bluetooth Numbers Database](https://github.com/NordicSemiconductor/bluetooth-numbers-database) by Nordic Semiconductor, under the BSD 3-Clause licence. Both licence texts are in `BTRemote/Licences`.
