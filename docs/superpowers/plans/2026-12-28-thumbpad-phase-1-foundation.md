# ThumbPad phase 1: foundation (implementation plan)

**Status:** executed on 2026-12-28, Tasks 0 to 12, merged into `main` at `70da4b4`.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the fork into the ThumbPad repository: adopt the base code, publish it as a standalone repository, rename what users, hosts and the store see, add the icon system and the credits screen, raise iOS to 17, and get a build onto an iPhone and into TestFlight.

**Architecture:** The code base is the `nathandaven` fork of `jqssun/darwin-bt-remote`, taken by fast-forward so its full history is kept. Swift types, targets and folders keep their names; only names that users, hosts or the store see change, made by one script and pinned by tests. Icons become one `Icon` enum backed by Material Symbols SVGs in the asset catalog, fetched by a script pinned to a commit.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, XcodeGen (`project.yml`), Homebrew tools (xcodegen, swiftformat, swiftlint), Python 3 standard library for the one-off scripts, fastlane metadata, GitHub CLI, GitHub Actions and Pages.

**Spec:** `docs/superpowers/specs/2026-12-28-thumbpad-roadmap.md`, sections "Phase 1 scope", "Icon system" and "Repository, identity and listing".

## Global Constraints

- **Checkout rule.** Tasks 1 and 2 run in the primary checkout (`/Volumes/ssd/github/darwin-bt-remote`) on `main`, before any worktree exists. Tasks 3–12 run on the branch `phase-1-foundation`; Task 12 merges it into `main` at its first step.
- **Names that stay.** Swift types, targets, scheme, project name and folders keep their names: `BTRemote`, `BTRemoteTests`, `Watch4PadWatch`, `Watch4Pad.app`.
- **Deployment targets.** iOS 17. macOS 13 and watchOS 10 are unchanged.
- **Icons.** Every icon is a case of `Icon` in `BTRemote/Icon.swift`, drawn through `Icon.image`: a Material Symbols Rounded SVG, 20 px, from commit `10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7`. After Task 6 no `systemName:` or `systemImage:` remains in `BTRemote/` or `Shared/`. The Watch targets keep SF Symbols. A label takes `image: Icon.x.image`, through the `Label` initializer that `Icon.swift` adds.
- **Accessibility.** The icon migration changes no accessibility label and no target size.
- **Localisation.** Every new string gets `en` and `zh-Hans` in `BTRemote/Localizable.xcstrings`.
- **Verification.** `scripts/check.sh` (Task 3) prints one line per suite. The app suite has 13 tests in 3 suites after Tasks 3 and 4, 15 in 5 suites after Tasks 5 and 6, 18 in 6 suites after Task 7, and 20 in 7 suites after Tasks 8 to 12. The package suite stays at 21.
- **Values from Task 2.** Repository name, visibility, bundle identifier and Team ID are asked once, in Task 2. This plan writes the proposed values (`froggeric/thumbpad`, `com.guigand.thumbpad`); if an answer differs, use the answer everywhere the proposed value appears.
- **Pushing.** Task 2 pushes `main`, after the user's answers. Task 10 pushes the branch, so the Pages workflow file is on GitHub; GitHub offers a workflow for dispatch only once its file is on the default branch, so the privacy page is first deployed when the branch is merged into `main`. Task 12 merges the branch into `main`, pushes it and checks the page, so the execution skill's final merge finds `main` level with the branch. No other task pushes.
- **Commits.** One commit per task that changes files, with the message given in the task. `git add` names files; never `git add -A`.
- **Formatting.** If `swiftformat --lint` names a file, run `swiftformat .` and go on. A formatting complaint is never a design decision.

**User decisions (already made):**

- Name "ThumbPad". Store title "ThumbPad: Bluetooth Trackpad". Subtitle "Wireless Mouse & Keyboard".
- Base code: the `nathandaven` fork at head `90e07c6`.
- A new standalone repository, because GitHub search hides forks. The full history is pushed.
- Icons: Material Symbols, Rounded. Static SVGs in the asset catalog and one `Icon` enum. Icon-only wherever an icon carries the meaning. Settings rows keep a short label.
- Minimum iOS 17. Mac and Watch targets keep building and are not the focus.
- Swift type and folder names stay. Display name, bundle identifiers, repository, README, store metadata and Watch app names change.
- Licence AGPL-3.0-only. TestFlight only for now. Free, with no ads and no in-app purchases.
- Store keywords: `remote,touchpad,pointer,media,presenter,clicker,hid,pc,mac,tv,mousepad,slides`.
- Privacy policy on GitHub Pages. Support through the repository's issues.

## Deferred decisions

Task 2 asked four questions, and the user answered them on 2026-12-28, before execution began: the repository is `froggeric/thumbpad`, public from the first push, so Task 2's Step 3 is skipped; the bundle identifier is `com.guigand.thumbpad`, with `.tests` and `.watchkitapp` beside it; the signing Team ID is written by Task 7 into `project.yml` and `fastlane/Appfile`, and nowhere in this plan. Task 2's Step 1 keeps the questions as they were asked.

## Review Focus

1. An icon-only button that loses its spoken label in the migration, so VoiceOver users hear nothing. Pinned in Task 6: the migration script fails if any file's count of `accessibilityLabel` lines changes.
2. An `Icon` case whose asset was never fetched, or an SVG that compiles to nothing, gives a blank button. Pinned in Task 5: `IconTests.asset` loads every case and counts painted pixels.
3. An icon that is not a template disappears on a black surface. Pinned in Task 5: `IconTests.asset` checks the template rendering mode.
4. The Watch app's companion identifier left pointing at the old app, so the Watch app never installs. Pinned in Task 7: `IdentityTests.watchCompanion`.
5. An old name left where a user or a host sees it: Simplified Chinese text, the advertised Bluetooth name, the device manufacturer. Pinned in Task 7: `IdentityTests.names`.

---

### Task 0: Tools

**Goal:** The machine can generate the Xcode project and run the linters and the tests.

**Files:**
- None. Nothing in the repository changes.

**Acceptance Criteria:**
- [ ] `xcodegen`, `swiftformat` and `swiftlint` each print a version.

**Verify:** `xcodegen --version && swiftformat --version && swiftlint version` → three version lines.

**Steps:**

- [ ] **Step 1: Install the tools**

```bash
brew install xcodegen swiftformat swiftlint
```

- [ ] **Step 2: Check them**

Run: `xcodegen --version && swiftformat --version && swiftlint version`
Expected: three version lines, for example `2.44.1`, `0.57.2`, `0.57.0`.

---

### Task 1: Adopt the base

**Goal:** `main` is the `nathandaven` base at `90e07c6`, with the design documents committed on top.

**Files:**
- Commit: `docs/superpowers/specs/2026-12-28-thumbpad-roadmap.md`
- Commit: `docs/superpowers/specs/2026-12-28-thumbpad-trackpad-design.md`
- Commit: `docs/superpowers/plans/2026-12-28-thumbpad-phase-1-foundation.md`

**Acceptance Criteria:**
- [ ] `HEAD` is `90e07c6` or the commit above it.
- [ ] The package suite passes with 21 tests.
- [ ] `git status --short` prints nothing.

**Verify:** `git log --oneline -2 && swift test --package-path BTHIDKit 2>&1 | tail -1` → `… docs: add the ThumbPad roadmap, trackpad design and phase 1 plan` above `90e07c6 ci: run both suites before a tag release`, then `✔ Test run with 21 tests in 3 suites passed after …`

**Steps:**

- [ ] **Step 1: Confirm the starting point**

Run, in the primary checkout:

```bash
cd /Volumes/ssd/github/darwin-bt-remote
git status --short
git log --oneline -1
```

Expected: `?? docs/` and `e64cae9 framework`. Anything else: stop and ask.

- [ ] **Step 2: Fetch the base and take it by fast-forward**

The pinned commit, not the moving branch. `--ff-only` refuses if `main` had commits of its own.

```bash
git remote add nathandaven https://github.com/nathandaven/darwin-bt-remote.git
git fetch nathandaven
git merge --ff-only 90e07c6cea17091a1e1c4f018497c56ec1089ca6
git log --oneline -1
```

Expected: `90e07c6 ci: run both suites before a tag release`. The untracked `docs/` stays.

- [ ] **Step 3: Run the package suite on the base**

Run: `swift test --package-path BTHIDKit 2>&1 | tail -1`
Expected: `✔ Test run with 21 tests in 3 suites passed after 0.0… seconds.`

- [ ] **Step 4: Commit the design documents**

```bash
git add docs/superpowers
git commit -m "docs: add the ThumbPad roadmap, trackpad design and phase 1 plan"
git status --short
```

Expected: no output from `git status`.

---

### Task 2: Standalone repository

**Goal:** The full history is on GitHub as a standalone repository, with `origin` pointing at it.

**Files:**
- Modify: git remotes only (`.git/config`). No tracked file changes.

**Acceptance Criteria:**
- [ ] `origin` fetches from the new repository, and `upstream`, `nathandaven` and `old-fork` are kept.
- [ ] `origin/main` holds both commits from Task 1.
- [ ] No tag was pushed.

**Verify:** `git remote -v | cut -c1-80 && git log --oneline origin/main -2 && git ls-remote --tags origin | wc -l` → `origin` is the new repository, the two commits are listed, and the tag count is `0`.

**Steps:**

- [ ] **Step 1: Ask the user four questions in one AskUserQuestion**

These are the deferred decisions. Each option carries its facts.

1. "Which name for the standalone ThumbPad repository? The spec proposes `thumbpad` and lists the name as unconfirmed. The name sets the repository address and the privacy page address; nothing else changes."
   - `thumbpad`: short, equal to the app name.
   - `darwin-bt-remote-thumbpad`: keeps the upstream name in the address.
2. "Public or private? A public repository publishes everything that is pushed, including the design documents in `docs/`, and anyone can fork it at once. A private repository spends your macOS Actions minutes on every push unless the macOS workflow is disabled, and needs a paid GitHub plan for the privacy page. Under both options the source is published before any public release."
   - `Private until the first public release`: unpublished for now, and can be made public later in one setting.
   - `Public now`: visible and searchable from the first push.
3. "Which bundle identifier? The spec proposes `com.guigand.thumbpad`, with `.tests` and `.watchkitapp` beside it, and lists it as unconfirmed. It is registered in your Apple developer team at the first device build, and it cannot change once the app is on the store. Code and type names do not change under either option."
   - `com.guigand.thumbpad`: matches the repository address.
   - `io.froggeric.thumbpad`: shorter, and tied to no domain.
4. "Which Team ID signs the app? It goes into `project.yml`, `fastlane/Appfile` and the device build. The code is identical under every option." Before asking, run `security find-identity -v -p codesigning` and make one option per Team ID it lists, described by its certificate kinds (for each: "n Apple Development certificates", "an Apple Distribution certificate"). Mark the one with an Apple Distribution certificate as the one that can upload to TestFlight from this Mac, and list it first.

- [ ] **Step 2: Create the repository and push `main`**

Rename the old fork remote first, so `origin` is free. Use `--private` or `--public` as answered. Do not push tags: they would start the upstream release workflow.

```bash
cd /Volumes/ssd/github/darwin-bt-remote
git remote rename origin old-fork
gh repo create froggeric/thumbpad --private \
  --description "Free Bluetooth trackpad, keyboard and media remote for iPhone. Nothing to install on the computer or TV." \
  --source . --remote origin
git push -u origin main
gh repo edit froggeric/thumbpad --add-topic ios --add-topic iphone --add-topic bluetooth \
  --add-topic hid --add-topic trackpad --add-topic keyboard --add-topic swiftui --add-topic corebluetooth
```

- [ ] **Step 3: Private repository only, disable the macOS workflow**

It builds an ad-hoc macOS app on every push to `main`, on macOS runners.

```bash
gh workflow disable build-macos-unsigned.yml
```

Re-enable it when the repository becomes public: `gh workflow enable build-macos-unsigned.yml`.

- [ ] **Step 4: Check**

Run the Verify command. Expected remotes: `origin` is `froggeric/thumbpad`, plus `old-fork`, `upstream` and `nathandaven`.

---

### Task 3: Branch and check script

**Goal:** One command runs the linters and every test suite and prints one result line per suite, and it records the base's numbers.

**Files:**
- Create: `scripts/check.sh`

**Acceptance Criteria:**
- [ ] `scripts/check.sh` exits 0 and prints four lines: lint, BTHIDKit (21 tests), iOS (13 tests), macOS (13 tests).
- [ ] The working tree is clean after the commit.

**Verify:** `scripts/check.sh` → `lint: swiftformat and swiftlint are clean`, `BTHIDKit: ✔ Test run with 21 tests in 3 suites passed after …`, `iOS: ✔ Test run with 13 tests in 3 suites passed after …`, `macOS: ✔ Test run with 13 tests in 3 suites passed after …`

**Steps:**

- [ ] **Step 1: Create the branch**

```bash
git switch -c phase-1-foundation
```

If the execution skill already created a branch for the work, stay on it and skip this.

- [ ] **Step 2: Create `scripts/check.sh`**

```bash
#!/usr/bin/env bash
# Every check in one run: the linters, then the test suites, one line per suite.
# Needs xcodegen (ci_post_clone.sh installs it), swiftformat and swiftlint:
#   brew install swiftformat swiftlint
set -euo pipefail
cd "$(dirname "$0")/.."

ci_scripts/ci_post_clone.sh

swiftformat --lint .
swiftlint lint --strict
echo "lint: swiftformat and swiftlint are clean"

# no Apple symbol name in the sources: every icon is drawn through Icon
symbol_names() {
    for dir in BTRemote Shared; do
        if [ -d "$dir" ]; then
            grep -rnE 'systemName|systemImage' "$dir" || true
        fi
    done
}
LEFT=$(symbol_names)
if [ -n "$LEFT" ]; then
    echo "$LEFT" >&2
    echo "Apple symbol names are not allowed: draw the icon through Icon" >&2
    exit 1
fi

# an id is unique; the same simulator name can exist under several runtimes.
# the list is captured first: a grep that stops early would fail under pipefail
SIMULATORS=$(xcrun simctl list devices available)
UDID=$(grep -m1 -iE 'iPhone.*\([0-9A-Fa-f-]{36}\)' <<<"$SIMULATORS" | grep -oE '[0-9A-Fa-f-]{36}' || true)
if [ -z "$UDID" ]; then
    echo "no iPhone simulator is installed: Xcode > Settings > Components" >&2
    exit 1
fi

LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT

tally() {
    # print the test summary of a command, or its errors when it fails
    if "$@" >"$LOG" 2>&1; then
        grep -E 'Test run with|Executed [0-9]+ tests?' "$LOG" | tail -1
    else
        grep -E 'error:|BUILD FAILED|TEST FAILED|failed after' "$LOG" | head -20
        return 1
    fi
}

tally swift test --package-path BTHIDKit | sed 's/^/BTHIDKit: /'
tally xcodebuild test -project BTRemote.xcodeproj -scheme BTRemote -configuration Debug \
    -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath .build/DerivedData \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO | sed 's/^/iOS: /'
tally xcodebuild test -project BTRemote.xcodeproj -scheme BTRemote -configuration Debug \
    -destination 'platform=macOS' -derivedDataPath .build/DerivedData \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO | sed 's/^/macOS: /'
```

- [ ] **Step 3: Run it on the untouched base**

```bash
chmod +x scripts/check.sh
scripts/check.sh
```

Expected: the four lines of the Verify command. The macOS run launches the app as the test host, so macOS may ask once for Bluetooth or local-network permission for `BTRemote`. Answer either way; the tests do not use Bluetooth.

- [ ] **Step 4: Commit**

```bash
git add scripts/check.sh
git commit -m "chore: add scripts/check.sh to lint and run every test suite"
```

---

### Task 4: iOS 17

**Goal:** The app, its tests and the Watch app build for iOS 17 and later.

**Files:**
- Modify: `project.yml:5` and `project.yml:17`

**Acceptance Criteria:**
- [ ] `IPHONEOS_DEPLOYMENT_TARGET` is `17.0` for the iOS build.
- [ ] `scripts/check.sh` passes with the counts of Task 3.

**Verify:** `scripts/check.sh && xcodebuild -project BTRemote.xcodeproj -scheme BTRemote -showBuildSettings -destination 'generic/platform=iOS Simulator' 2>/dev/null | grep ' IPHONEOS_DEPLOYMENT_TARGET'` → the four lines of Task 3, then `    IPHONEOS_DEPLOYMENT_TARGET = 17.0`

**Steps:**

- [ ] **Step 1: Raise the target in both places**

`project.yml` line 5: `    iOS: "15.0"` becomes `    iOS: "17.0"`.
`project.yml` line 17: `    IPHONEOS_DEPLOYMENT_TARGET: "15.0"` becomes `    IPHONEOS_DEPLOYMENT_TARGET: "17.0"`.

- [ ] **Step 2: Check**

Run the Verify command.

- [ ] **Step 3: Commit**

```bash
git add project.yml
git commit -m "build: raise the iOS deployment target to 17"
```

---

### Task 5: Icon system

**Goal:** One `Icon` enum names every icon the app draws, each backed by a template SVG in the asset catalog, and the licence texts the app ships are bundled.

**Files:**
- Create: `BTRemote/Icon.swift`
- Create: `scripts/fetch_icons.py`
- Create: `BTRemoteTests/IconTests.swift`
- Generated by the script: 56 imagesets in `BTRemote/Assets.xcassets/`, one per `Icon` case
- Generated by the script: `BTRemote/Licences/ThumbPad-AGPL-3.0.txt`, `BTRemote/Licences/Material-Symbols-Apache-2.0.txt`, `BTRemote/Licences/Nordic-Bluetooth-Numbers-BSD-3-Clause.txt`

**Acceptance Criteria:**
- [ ] Every `Icon` case has an asset that is a template and paints pixels (56 cases).
- [ ] The three licence texts are in the app bundle and hold the expected text.
- [ ] `scripts/check.sh` passes with 15 app tests on iOS and on macOS.
- [ ] Every imageset other than `AppIcon` is named after an `Icon` case.

**Verify:** `scripts/check.sh` → `BTHIDKit: ✔ Test run with 21 tests in 3 suites passed`, `iOS: ✔ Test run with 15 tests in 5 suites passed`, `macOS: ✔ Test run with 15 tests in 5 suites passed`

**Steps:**

- [ ] **Step 1: Write the failing tests**

`BTRemoteTests/IconTests.swift`:

```swift
@testable import BTRemote
import Testing

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

@Suite("Icon")
struct IconTests {
    @Test("every icon has an asset that takes the tint and paints something", arguments: Icon.allCases)
    func asset(icon: Icon) throws {
        #if canImport(UIKit)
            let image = try #require(UIImage(named: icon.rawValue))
            #expect(image.renderingMode == .alwaysTemplate)
            #expect(paintedPixels(image.withTintColor(.black, renderingMode: .alwaysOriginal)) > 12)
        #else
            let image = try #require(NSImage(named: icon.rawValue))
            #expect(image.isTemplate)
        #endif
    }

    #if canImport(UIKit)
        /// pixels, out of 20 × 20, that an image paints
        private func paintedPixels(_ image: UIImage) -> Int {
            guard
                let context = CGContext(
                    data: nil, width: 20, height: 20, bitsPerComponent: 8, bytesPerRow: 80,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return 0 }
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: 20, height: 20))
            UIGraphicsPopContext()
            let bytes = context.data?.assumingMemoryBound(to: UInt8.self)
            return (0 ..< 400).filter { (bytes?[$0 * 4 + 3] ?? 0) > 0 }.count
        }
    #endif
}

@Suite("Licences")
struct LicenceTextTests {
    @Test("the three licence texts are bundled")
    func texts() throws {
        let files = [
            ("ThumbPad-AGPL-3.0", "GNU AFFERO GENERAL PUBLIC LICENSE"),
            ("Material-Symbols-Apache-2.0", "Apache License"),
            ("Nordic-Bluetooth-Numbers-BSD-3-Clause", "Nordic Semiconductor")
        ]
        for (name, phrase) in files {
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "txt"))
            #expect(try String(contentsOf: url, encoding: .utf8).contains(phrase))
        }
    }
}
```

- [ ] **Step 2: Run, and see it fail**

Run: `scripts/check.sh`
Expected: the script stops at its first failing suite, so the `iOS:` lines end with `cannot find 'Icon' in scope`; there is no `macOS:` line yet.

- [ ] **Step 3: Create `BTRemote/Icon.swift`**

The case name is the Material name in camel case, with an explicit value where the two differ. SwiftUI has no `Label(_:image:)` that takes an `Image` value, so the file ends with the initializer the call sites use: `Label(title, image: Icon.x.image)`.

```swift
import SwiftUI

/// Every icon the app draws. Each case is one Material Symbols (Rounded) image in the asset catalog:
/// 20 points at its natural size, kept as a vector and rendered as a template, so it takes the tint.
///
/// To add an icon, add a case, run `python3 scripts/fetch_icons.py` and commit the new imageset.
enum Icon: String, CaseIterable {
    case add
    case addCircle = "add_circle"
    case arrowBack = "arrow_back"
    case arrowDownward = "arrow_downward"
    case arrowUpward = "arrow_upward"
    case check
    case chevronLeft = "chevron_left"
    case chevronRight = "chevron_right"
    case closedCaption = "closed_caption"
    case code
    case copyright
    case delete
    case devices
    case expandLess = "expand_less"
    case expandMore = "expand_more"
    case fastForward = "fast_forward"
    case fastRewind = "fast_rewind"
    case gesture
    case help
    case home
    case info
    case keyboard
    case keyboardArrowDown = "keyboard_arrow_down"
    case keyboardArrowLeft = "keyboard_arrow_left"
    case keyboardArrowRight = "keyboard_arrow_right"
    case keyboardArrowUp = "keyboard_arrow_up"
    case keyboardBackspace = "keyboard_backspace"
    case keyboardCommandKey = "keyboard_command_key"
    case keyboardControlKey = "keyboard_control_key"
    case keyboardOptionKey = "keyboard_option_key"
    case keyboardReturn = "keyboard_return"
    case keyboardTab = "keyboard_tab"
    case language
    case link
    case linkOff = "link_off"
    case looksOne = "looks_one"
    case looksThree = "looks_3"
    case looksTwo = "looks_two"
    case menu
    case moreHoriz = "more_horiz"
    case playCircle = "play_circle"
    case playPause = "play_pause"
    case powerSettingsNew = "power_settings_new"
    case refresh
    case remove
    case search
    case settings
    case settingsInputAntenna = "settings_input_antenna"
    case shift
    case stopCircle = "stop_circle"
    case touchApp = "touch_app"
    case tune
    case tvRemote = "tv_remote"
    case volumeDown = "volume_down"
    case volumeOff = "volume_off"
    case volumeUp = "volume_up"

    /// The icon at its natural size.
    var image: Image {
        Image(rawValue)
    }
}

extension Label where Title == Text, Icon == Image {
    /// SwiftUI's `Label(_:image:)` takes an image name. This one takes an icon's image.
    init(_ titleKey: LocalizedStringKey, image: Image) {
        self.init { Text(titleKey) } icon: { image }
    }
}
```

- [ ] **Step 4: Create `scripts/fetch_icons.py`**

```python
#!/usr/bin/env python3
"""Fetch every icon of BTRemote/Icon.swift as an Xcode imageset, with the licence texts the app ships.

Usage: python3 scripts/fetch_icons.py

To add an icon, add a case to the enum, run this script and commit the new imageset.
The sources are pinned to commits, so two runs produce the same files.
"""
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICON_SWIFT = ROOT / "BTRemote" / "Icon.swift"
ASSETS = ROOT / "BTRemote" / "Assets.xcassets"
LICENCES = ROOT / "BTRemote" / "Licences"

PIXELS = 20  # the natural size of every icon, in points
RAW = "https://raw.githubusercontent.com"
MATERIAL = f"{RAW}/google/material-design-icons/10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7"  # 2026-10-23
NORDIC = f"{RAW}/NordicSemiconductor/bluetooth-numbers-database/5c795f597125b7be0d5033fb648e9b6f5e09d9c9"  # 2026-11-13

LICENCE_FILES = {
    "Material-Symbols-Apache-2.0.txt": f"{MATERIAL}/LICENSE",
    "Nordic-Bluetooth-Numbers-BSD-3-Clause.txt": f"{NORDIC}/LICENSE",
}


def icon_names():
    """The asset name of every case, one case per line."""
    source = ICON_SWIFT.read_text(encoding="utf-8")
    cases = re.findall(r'^\s*case (\w+)(?: = "([\w-]+)")?,?$', source, re.MULTILINE)
    if not cases:
        sys.exit(f"no case found in {ICON_SWIFT}")
    names = [explicit or case for case, explicit in cases]
    if len(set(names)) != len(names):
        sys.exit("two cases name the same asset")
    return names


def imageset(name):
    return json.dumps(
        {
            "images": [{"filename": f"{name}.svg", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"},
        },
        indent=2,
        separators=(",", " : "),
    ) + "\n"


def fetch(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        return response.read()


def write(path, data):
    if path.exists() and path.read_bytes() == data:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return True


def main():
    names = icon_names()
    written = 0
    for name in names:
        svg = f"{MATERIAL}/symbols/web/{name}/materialsymbolsrounded/{name}_{PIXELS}px.svg"
        folder = ASSETS / f"{name}.imageset"
        written += write(folder / f"{name}.svg", fetch(svg))
        written += write(folder / "Contents.json", imageset(name).encode())
    for filename, url in LICENCE_FILES.items():
        written += write(LICENCES / filename, fetch(url))
    written += write(LICENCES / "ThumbPad-AGPL-3.0.txt", (ROOT / "LICENSE").read_bytes())
    print(f"{len(names)} icons and {len(LICENCE_FILES) + 1} licence texts checked, {written} files written")


if __name__ == "__main__":
    main()
```

- [ ] **Step 5: Fetch the assets**

```bash
python3 scripts/fetch_icons.py
git status --short | grep -c 'imageset/'
```

Expected: `56 icons and 3 licence texts checked, 115 files written` (two files per icon, plus three), then `56` (git lists an untracked directory with a trailing slash, so the pattern counts the directories). Run the script a second time: it reports `0 files written`.

- [ ] **Step 6: Format**

Run: `swiftformat .` (format in place). Task 5's Swift files come from the plan's code blocks, so they are formatted before `scripts/check.sh` runs its linters.
Expected: `SwiftFormat completed`, with no error line.

- [ ] **Step 7: Run the tests and see them pass**

Run: `scripts/check.sh`
Expected: the three lines of the Verify command.

- [ ] **Step 8: Check that every imageset belongs to a case**

```bash
comm -3 \
  <(ls -d BTRemote/Assets.xcassets/*.imageset | xargs -n1 basename | sed 's/\.imageset$//' | grep -vx AppIcon | sort) \
  <(grep -oE '^[[:space:]]*case [a-z][A-Za-z0-9]*( = "[a-z0-9_]+")?' BTRemote/Icon.swift | sed -E 's/^[[:space:]]*case [A-Za-z0-9]+ = "([^"]+)"$/\1/; s/^[[:space:]]*case //' | sort)
```

Expected: no output. The extraction is anchored to lines that begin a case, so the enum's doc comment ("Each case is…") is not read as one.

- [ ] **Step 9: Commit**

```bash
git add BTRemote/Icon.swift BTRemote/Assets.xcassets BTRemote/Licences scripts/fetch_icons.py BTRemoteTests/IconTests.swift
git commit -m "feat: draw every icon from one Material Symbols enum"
```

---

### Task 6: Migrate the call sites

**Goal:** The app draws its Apple symbols through `Icon`, with no label and no target size changed.

**Files:**
- Modify: `BTRemote/ContentView.swift`, `BTRemote/DeviceListView.swift`, `BTRemote/DeviceRow.swift`, `BTRemote/DPadView.swift`, `BTRemote/GuideView.swift`, `BTRemote/KeyboardView.swift`, `BTRemote/RemoteTabView.swift`, `BTRemote/RemoteView.swift`, `BTRemote/SettingsView.swift`, `BTRemote/SetupView.swift`, `BTRemote/TrackpadPanel.swift`
- Script, not committed: `/tmp/thumbpad-migrate-icons.py`

**Acceptance Criteria:**
- [ ] `grep -rnE 'systemName|systemImage' BTRemote Shared` prints nothing.
- [ ] No file has fewer `accessibilityLabel` lines than before: the script stops if one is lost.
- [ ] `scripts/check.sh` passes with 15 app tests on iOS and on macOS.

**Verify:** `grep -rnE 'systemName|systemImage' BTRemote Shared; scripts/check.sh` → no lines from `grep`, then `BTHIDKit: ✔ Test run with 21 tests in 3 suites passed`, `iOS: ✔ Test run with 15 tests in 5 suites passed`, `macOS: ✔ Test run with 15 tests in 5 suites passed`

**Steps:**

- [ ] **Step 1: Record the labels before the change**

Run: `grep -rc accessibilityLabel --include='*.swift' BTRemote | grep -v ':0$'`
Keep the output. The script compares against the same count taken before it edits.

- [ ] **Step 2: Create the migration script at `/tmp/thumbpad-migrate-icons.py`**

It applies exact edits first, then patterns, and writes nothing unless every check passes. In a pattern, the last group is the Apple symbol and `\g<1>` in the replacement keeps what was captured before it, so `.init(.rewind, "backward.fill"` becomes `.init(.rewind, Icon.fastRewind`.`

```python
#!/usr/bin/env python3
"""One-off: moves every Apple symbol in BTRemote/ to the Icon enum. Run from the repository root."""
import re
import sys
from pathlib import Path

APP = Path("BTRemote")

# Apple symbol -> Icon case, per file. A symbol missing here stops the script.
SYMBOLS = {
    "ContentView.swift": {"gearshape": "settings", "keyboard": "keyboard", "slider.horizontal.3": "tune"},
    "DeviceListView.swift": {"stop.circle": "stopCircle", "magnifyingglass": "search", "ellipsis": "moreHoriz"},
    "DeviceRow.swift": {"info.circle": "info", "checkmark": "check"},
    "SettingsView.swift": {
        "globe": "language", "hand.draw": "gesture",
        "chevron.left.forwardslash.chevron.right": "code", "trash": "delete",
    },
    "SetupView.swift": {
        "questionmark.circle": "help", "play.circle": "playCircle", "stop.circle": "stopCircle",
        "antenna.radiowaves.left.and.right": "settingsInputAntenna",
        "dot.radiowaves.left.and.right": "devices", "plus.circle": "addCircle",
        "arrow.clockwise": "refresh", "trash": "delete",
        "rectangle.and.hand.point.up.left": "touchApp",
    },
    "RemoteTabView.swift": {"keyboard": "keyboard", "gamecontroller": "tvRemote", "ellipsis": "moreHoriz"},
    "KeyboardView.swift": {
        "keyboard": "keyboard", "control": "keyboardControlKey",
        "arrow.right.to.line": "keyboardTab", "delete.left": "keyboardBackspace",
        "arrow.up": "keyboardArrowUp", "arrow.left": "keyboardArrowLeft",
        "arrow.down": "keyboardArrowDown", "arrow.right": "keyboardArrowRight",
        "return": "keyboardReturn", "shift": "shift", "command": "keyboardCommandKey",
        "option": "keyboardOptionKey",
    },
    "RemoteView.swift": {
        "gamecontroller": "tvRemote", "backward.fill": "fastRewind", "playpause.fill": "playPause",
        "forward.fill": "fastForward", "speaker.wave.3.fill": "volumeUp",
        "speaker.wave.1.fill": "volumeDown", "speaker.slash.fill": "volumeOff",
        "plus": "add", "minus": "remove", "captions.bubble": "closedCaption",
        "arrow.left": "arrowBack", "house.fill": "home", "list.bullet": "menu",
        "power": "powerSettingsNew",
    },
    "GuideView.swift": {"1": "looksOne", "2": "looksTwo", "3": "looksThree"},
    "DPadView.swift": {
        "chevron.up": "expandLess", "chevron.down": "expandMore",
        "chevron.left": "chevronLeft", "chevron.right": "chevronRight",
    },
    "TrackpadPanel.swift": {"arrow.up": "arrowUpward", "arrow.down": "arrowDownward"},
}

# (pattern, replacement with {} for the case and \g<1> for the text before the symbol, files it applies to or None for all)
PATTERNS = [
    (r'Image\(systemName: "([\w.]+)"\)', "Icon.{}.image", None),
    (r'systemImage: "([\w.]+)"\)', "image: Icon.{}.image)", None),
    (r'\.symbol\("([\w.]+)"\)', ".symbol(Icon.{})", ["KeyboardView.swift"]),
    (r'(\.init\(\.\w+, )"([\w.]+)"', r"\g<1>Icon.{}", ["RemoteView.swift"]),
    (r'step\("(\d)\.circle"', "step(Icon.{}", ["GuideView.swift"]),
    (r'NotConnectedView\(icon: "([\w.]+)"', "NotConnectedView(icon: Icon.{}", None),
    (r'accessoryKey\("([\w.]+)"', "accessoryKey(Icon.{}", None),
    (r'arrow\("([\w.]+)"\)', "arrow(Icon.{})", ["DPadView.swift"]),
    (r'scrollButton\("([\w.]+)"', "scrollButton(Icon.{}", ["TrackpadPanel.swift"]),
]

# Exact text, per file: (old, new, how many times the old text must occur)
EDITS = {
    "SetupView.swift": [
        ('Image(systemName: isLive ? "link.circle.fill" : "link.circle")',
         "(isLive ? Icon.link : Icon.linkOff).image", 1),
    ],
    "KeyboardView.swift": [
        ('KeyCap(.symbol("escape"), L10n.Keyboard.esc, .key(.escape))',
         'KeyCap(.text(L10n.Keyboard.esc), L10n.Keyboard.esc, .key(.escape))', 1),
        ('accessoryKey("escape", L10n.Keyboard.esc) { press(.escape) }',
         'textKey(L10n.Keyboard.esc) { press(.escape) }', 1),
        ("    private func accessoryKey(_ symbol: String, _ label: LocalizedStringKey, _ tap: @escaping () -> Void) -> some View {\n"
         "        Button {\n"
         "            Haptics.tap()\n"
         "            tap()\n"
         "        } label: {\n"
         "            Image(systemName: symbol).foregroundStyle(Color.primary)\n"
         "        }\n"
         "        .accessibilityLabel(label)\n"
         "    }\n",
         "    private func accessoryKey(_ icon: Icon, _ label: LocalizedStringKey, _ tap: @escaping () -> Void) -> some View {\n"
         "        key(label, tap) { icon.image.foregroundStyle(Color.primary) }\n"
         "    }\n"
         "\n"
         "    /// Escape has no Material glyph, so it keeps a text label.\n"
         "    private func textKey(_ label: LocalizedStringKey, _ tap: @escaping () -> Void) -> some View {\n"
         "        key(label, tap) { Text(label).font(.body) }\n"
         "    }\n"
         "\n"
         "    private func key(_ label: LocalizedStringKey, _ tap: @escaping () -> Void, @ViewBuilder view: () -> some View) -> some View {\n"
         "        Button {\n"
         "            Haptics.tap()\n"
         "            tap()\n"
         "        } label: {\n"
         "            view()\n"
         "        }\n"
         "        .accessibilityLabel(label)\n"
         "    }\n", 1),
        ("        case let .symbol(name): Image(systemName: name).font(.body)",
         "        case let .symbol(icon): icon.image", 1),
        ("        case symbol(String)", "        case symbol(Icon)", 1),
    ],
    "RemoteTabView.swift": [
        ("    let icon: String", "    let icon: Icon", 1),
        ("            Image(systemName: icon)\n"
         "                .font(.system(size: 56))\n",
         "            icon.image\n"
         "                .resizable()\n"
         "                .scaledToFit()\n"
         "                .frame(width: 56, height: 56)\n", 1),
    ],
    "DPadView.swift": [
        ("    private func arrow(_ icon: String) -> some View {\n"
         "        Image(systemName: icon)\n"
         "            .font(.title2.weight(.semibold))\n",
         "    private func arrow(_ icon: Icon) -> some View {\n"
         "        icon.image\n", 1),
    ],
    "TrackpadPanel.swift": [
        ("    private func scrollButton(_ icon: String, _ label:",
         "    private func scrollButton(_ icon: Icon, _ label:", 1),
        ("            label: { Image(systemName: icon).font(.body) }",
         "            label: { icon.image }", 1),
    ],
    "GuideView.swift": [
        ("    private func step(_ icon: String, _ text: LocalizedStringKey) -> some View {",
         "    private func step(_ icon: Icon, _ text: LocalizedStringKey) -> some View {", 1),
        ("    private func step(_ icon: String, _ text: Text) -> some View {",
         "    private func step(_ icon: Icon, _ text: Text) -> some View {", 1),
        ("        Label { text } icon: { Image(systemName: icon) }",
         "        Label { text } icon: { icon.image }", 1),
    ],
    "RemoteView.swift": [
        ("    let icon: String", "    let icon: Icon", 1),
        ("    init(_ key: ConsumerKey, _ icon: String, _ label: LocalizedStringKey) {",
         "    init(_ key: ConsumerKey, _ icon: Icon, _ label: LocalizedStringKey) {", 1),
        ("    init(_ report: ConsumerReport, _ icon: String, _ label: LocalizedStringKey) {",
         "    init(_ report: ConsumerReport, _ icon: Icon, _ label: LocalizedStringKey) {", 1),
        ("            label: { Image(systemName: button.icon).font(.title3) }",
         "            label: { button.icon.image }", 2),
    ],
}

LABELS = "accessibilityLabel"


def main():
    files = sorted(APP.glob("*.swift")) + sorted(Path("Shared").glob("*.swift"))
    edited = {}
    for path in files:
        original = path.read_text(encoding="utf-8")
        text = original
        for old, new, expected in EDITS.get(path.name, []):
            found = text.count(old)
            if found != expected:
                sys.exit(f"{path.name}: {old.splitlines()[0][:60]!r} found {found} times, expected {expected}")
            text = text.replace(old, new)
        for pattern, replacement, only in PATTERNS:
            if only and path.name not in only:
                continue

            def replace(match):
                symbol = match.group(match.lastindex)
                case = SYMBOLS.get(path.name, {}).get(symbol)
                if case is None:
                    sys.exit(f"{path.name}: no Icon for {symbol!r}")
                return match.expand(replacement.format(case))

            text = re.sub(pattern, replace, text)
        if re.search(r"systemName|systemImage", text):
            sys.exit(f"{path.name}: an Apple symbol is left")
        if text.count(LABELS) < original.count(LABELS):
            sys.exit(f"{path.name}: a {LABELS} line was lost")
        if text != original:
            edited[path] = text
    for path, text in edited.items():
        path.write_text(text, encoding="utf-8")
    print(f"{len(edited)} files rewritten, no Apple symbol left, no label lost")


if __name__ == "__main__":
    main()
```

- [ ] **Step 3: Run the migration script**

```bash
python3 /tmp/thumbpad-migrate-icons.py
swiftformat .
git diff --stat | tail -3
```

Expected: `11 files rewritten, no Apple symbol left, no label lost`, then a diff stat of 11 files.

- [ ] **Step 4: Check**

Run the Verify command.

- [ ] **Step 5: Commit**

```bash
git add BTRemote
git commit -m "refactor: draw the existing icons through Icon"
```

---

### Task 7: Rename the identity

**Goal:** Users, hosts and the store see ThumbPad, in both languages, while Swift type and folder names stay.

**Files:**
- Modify: `project.yml`, `BTRemote/Info.plist`, `BTRemote/InfoPlist.xcstrings`, `BTRemote/Localizable.xcstrings`, `BTRemote/Combo.swift`, `WatchApp/Info.plist`, `WatchComplication/Info.plist`, `WatchComplication/Watch4PadComplication.swift`
- Rewrite: `fastlane/Appfile`
- Create: `BTRemoteTests/TestSupport.swift`, `BTRemoteTests/IdentityTests.swift`
- Script, not committed: `/tmp/thumbpad-rename-identity.py`

**Acceptance Criteria:**
- [ ] The bundle identifiers are `com.guigand.thumbpad`, `.tests` and `.watchkitapp`; the Watch app names the app as its companion.
- [ ] Display name, advertised Bluetooth name, provider name and device manufacturer are ThumbPad in English and in Simplified Chinese.
- [ ] `scripts/check.sh` passes with 18 app tests on iOS and on macOS.

**Verify:** `scripts/check.sh` → `BTHIDKit: ✔ Test run with 21 tests in 3 suites passed`, `iOS: ✔ Test run with 18 tests in 6 suites passed`, `macOS: ✔ Test run with 18 tests in 6 suites passed`

**Steps:**

- [ ] **Step 1: Write the failing tests**

`BTRemoteTests/TestSupport.swift`:

```swift
@testable import BTRemote
import Foundation
import Testing

/// The app's strings for one language, whatever language the test host runs in.
func appBundle(for language: String) throws -> Bundle {
    let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
    return try #require(Bundle(path: path))
}
```

`BTRemoteTests/IdentityTests.swift`:

```swift
@testable import BTRemote
import Foundation
import Testing

@Suite("Identity")
struct IdentityTests {
    @Test("the app carries the ThumbPad bundle identifier")
    func bundleIdentifier() {
        #expect(Bundle.main.bundleIdentifier == "com.guigand.thumbpad")
    }

    @Test("the display name, the advertised name and the device identity are ThumbPad's, in both languages")
    @MainActor
    func names() throws {
        #expect(Bundle.main.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist") == "ThumbPad")
        #expect(L10n.Bluetooth.advertisedName == "ThumbPad")
        #expect(L10n.Bluetooth.providerName == "ThumbPad")
        for language in ["en", "zh-Hans"] {
            let bundle = try appBundle(for: language)
            #expect(bundle.localizedString(forKey: "bluetooth.advertised_name", value: nil, table: nil) == "ThumbPad")
            #expect(bundle.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist") == "ThumbPad")
            let usage = bundle.localizedString(forKey: "NSBluetoothAlwaysUsageDescription", value: nil, table: "InfoPlist")
            #expect(usage.hasPrefix("ThumbPad"))
        }
        let identity = Combo().identity
        #expect(identity.manufacturer == "ThumbPad")
        #expect(identity.model == "ThumbPad-1.0")
    }

    @Test("the Watch app names this app as its companion")
    func watchCompanion() throws {
        #if os(iOS)
            let url = try #require(Bundle.main.url(forResource: "Watch4Pad", withExtension: "app", subdirectory: "Watch"))
            let info = try #require(NSDictionary(contentsOf: url.appendingPathComponent("Info.plist")) as? [String: Any])
            #expect(info["WKCompanionAppBundleIdentifier"] as? String == Bundle.main.bundleIdentifier)
        #endif
    }
}
```

- [ ] **Step 2: Run, and see it fail**

Run: `scripts/check.sh`
Expected: the script stops at its first failing suite, so the `iOS:` lines report `Identity` tests failing, among them `bundleIdentifier`; there is no `macOS:` line yet.

- [ ] **Step 3: Create the rename script at `/tmp/thumbpad-rename-identity.py`**

It takes the Team ID from Task 2 as its argument and writes nothing unless every count matches.

```python
#!/usr/bin/env python3
"""One-off: renames what users, hosts and the store see. Run from the repository root with the Team ID."""
import json
import sys
from pathlib import Path

BUNDLE = "com.guigand.thumbpad"
PREFIX = BUNDLE.rsplit(".", 1)[0]
REPOSITORY = "https://github.com/froggeric/thumbpad"
OLD_TOKENS = ("BT Remote", "BTRemote", "Bluetooth Remote", "Watch4Pad", "蓝牙遥控器")

# path: [(old, new, how many times the old text must occur)]
TEXT = {
    "project.yml": [
        ("bundleIdPrefix: io.github.jqssun", f"bundleIdPrefix: {PREFIX}", 1),
        ("io.github.jqssun.btremote", BUNDLE, 4),
        ("        CFBundleDisplayName: Watch4Pad\n        CFBundleName: Watch4Pad\n",
         "        CFBundleDisplayName: ThumbPad\n        CFBundleName: ThumbPad\n", 1),
        ('    DEVELOPMENT_TEAM: ""', '    DEVELOPMENT_TEAM: "{TEAM}"', 1),
    ],
    "BTRemote/Info.plist": [
        ("<string>Bluetooth Remote</string>", "<string>ThumbPad</string>", 2),
        ("BT Remote uses Bluetooth as a keyboard and mouse.", "ThumbPad uses Bluetooth as a keyboard and mouse.", 1),
    ],
    "BTRemote/Combo.swift": [
        ('manufacturer: "BTRemote",', 'manufacturer: "ThumbPad",', 1),
        ('model: "BTRemote-1.0",', 'model: "ThumbPad-1.0",', 1),
    ],
    "BTRemote/AppSettings.swift": [
        ("https://github.com/nathandaven/darwin-bt-remote", REPOSITORY, 2),
    ],
    "WatchApp/Info.plist": [
        ("<string>Watch4Pad</string>", "<string>ThumbPad</string>", 2),
        ("<string>io.github.jqssun.btremote</string>", f"<string>{BUNDLE}</string>", 1),
    ],
    "WatchComplication/Info.plist": [
        ("<string>Watch4Pad</string>", "<string>ThumbPad</string>", 1),
        ("<string>Watch4PadComplications</string>", "<string>ThumbPadComplications</string>", 1),
    ],
    "WatchComplication/Watch4PadComplication.swift": [
        ('"Watch4Pad"', '"ThumbPad"', 4),
        ('"Watch4Pad remote"', '"ThumbPad remote"', 1),
        ('"Open the Watch4Pad remote."', '"Open the ThumbPad remote."', 1),
    ],
}
OLD_NAMES = {
    "BTRemote/Localizable.xcstrings": (
        [("BT Remote", "ThumbPad")],
        {"app.title": "ThumbPad", "bluetooth.advertised_name": "ThumbPad", "bluetooth.provider_name": "ThumbPad"},
    ),
    "BTRemote/InfoPlist.xcstrings": (
        [("Bluetooth Remote", "ThumbPad"), ("蓝牙遥控器", "ThumbPad")],
        {"CFBundleDisplayName": "ThumbPad", "CFBundleName": "ThumbPad"},
    ),
}
APPFILE = f'app_identifier("{BUNDLE}")\nteam_id("{{TEAM}}")\n'


def catalog(path, replacements, force):
    """The catalogue as text with the old names replaced. Exits if an old name survives."""
    data = json.loads(path.read_text(encoding="utf-8"))
    for key, entry in data["strings"].items():
        for localization in entry["localizations"].values():
            value = localization["stringUnit"]["value"]
            for old, new in replacements:
                value = value.replace(old, new)
            value = force.get(key, value)
            if any(token in value for token in OLD_TOKENS):
                sys.exit(f"{path}: {value!r} still carries an old name")
            localization["stringUnit"]["value"] = value
    return json.dumps(data, indent=2, ensure_ascii=False, sort_keys=True) + "\n"


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: rename-identity.py <Team ID>")
    team = sys.argv[1]
    outputs = {}
    for name, edits in TEXT.items():
        text = Path(name).read_text(encoding="utf-8")
        for old, new, expected in edits:
            found = text.count(old)
            if found != expected:
                sys.exit(f"{name}: {old[:50]!r} found {found} times, expected {expected}")
            text = text.replace(old, new, expected)
        outputs[Path(name)] = text.replace("{TEAM}", team)
    for name, (replacements, force) in OLD_NAMES.items():
        path = Path(name)
        outputs[path] = catalog(path, replacements, force)
    outputs[Path("fastlane/Appfile")] = APPFILE.replace("{TEAM}", team)
    for path, content in outputs.items():
        path.write_text(content, encoding="utf-8")

if __name__ == "__main__":
    main()
```

- [ ] **Step 4: Format**

Run: `swiftformat .` (format in place). Task 7's Swift files come from the plan's code blocks, so they are formatted before `scripts/check.sh` runs its linters.
Expected: `SwiftFormat completed`, with no error line.

- [ ] **Step 5: Run the rename script, with the Team ID from Task 2**

```bash
python3 /tmp/thumbpad-rename-identity.py ABCDE12345
scripts/check.sh
```

Expected: no output from the script, then the three lines of the Verify command.

Then add a space by hand in `BTRemote/InfoPlist.xcstrings`: the script replaces `蓝牙遥控器` with `ThumbPad` and leaves the zh-Hans usage description as `ThumbPad使用蓝牙，…`; make it `ThumbPad 使用蓝牙，…`, like the other zh-Hans strings of the rename.

- [ ] **Step 6: Look for old names in code and plists**

```bash
git grep -nE 'jqssun|Bluetooth Remote|BTRemote-|Watch4Pad' -- project.yml BTRemote WatchApp WatchComplication Shared ':!*.xcstrings' | cut -c1-120
```

Expected: only lines that name the Watch target, its build product, and the `Watch4PadComplication` type or its widget kind.

- [ ] **Step 7: Commit**

```bash
git add project.yml BTRemote/Info.plist BTRemote/InfoPlist.xcstrings BTRemote/Localizable.xcstrings BTRemote/Combo.swift \
  BTRemote/AppSettings.swift WatchApp/Info.plist WatchComplication/Info.plist WatchComplication/Watch4PadComplication.swift \
  fastlane/Appfile BTRemoteTests/TestSupport.swift BTRemoteTests/IdentityTests.swift
git commit -m "refactor: rename the app identity to ThumbPad"
```

---

### Task 8: Credits screen

**Goal:** Settings opens a credits screen with the version, the project's licence and the third-party licences it ships, each readable in full.

**Files:**
- Create: `BTRemote/CreditsView.swift`, `BTRemote/L10nCredits.swift`, `BTRemoteTests/CreditsTests.swift`
- Modify: `BTRemote/SettingsView.swift:119` (a section inserted before the Advanced section), `BTRemote/AppSettings.swift:36` (three URLs appended), `BTRemote/Localizable.xcstrings`
- Script, not committed: `/tmp/thumbpad-credits-strings.py`

**Acceptance Criteria:**
- [ ] Every credits string exists in English and in Simplified Chinese (9 keys).
- [ ] Settings shows a Credits row that opens the screen.
- [ ] `scripts/check.sh` passes with 20 app tests on iOS and on macOS.

**Verify:** `scripts/check.sh` → `BTHIDKit: ✔ Test run with 21 tests in 3 suites passed`, `iOS: ✔ Test run with 20 tests in 7 suites passed`, `macOS: ✔ Test run with 20 tests in 7 suites passed`

**Steps:**

- [ ] **Step 1: Write the failing test**

`BTRemoteTests/CreditsTests.swift`:

```swift
@testable import BTRemote
import Foundation
import Testing

@Suite("Credits")
struct CreditsTests {
    @Test("every credits string exists in English and in Simplified Chinese")
    func strings() throws {
        let keys = [
            "settings.credits", "credits.version", "credits.app_licence", "credits.upstream",
            "credits.icons", "credits.bluetooth_names", "credits.read_licence", "credits.licence_title",
            "credits.missing"
        ]
        for language in ["en", "zh-Hans"] {
            let bundle = try appBundle(for: language)
            for key in keys {
                #expect(bundle.localizedString(forKey: key, value: "missing", table: nil) != "missing", "\(language) lacks \(key)")
            }
        }
    }

    @Test("the version line ends with the build number in brackets")
    func versionLine() throws {
        let build = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
        #expect(CreditsView.version.hasSuffix(" (\(build))"))
    }
}
```

- [ ] **Step 2: Run, and see it fail**

Run: `scripts/check.sh`
Expected: the script stops at its first failing suite, so the `iOS:` lines end with `cannot find 'CreditsView' in scope`; there is no `macOS:` line yet.

- [ ] **Step 3: Add the strings**

Create `BTRemote/L10nCredits.swift`:

```swift
import Foundation
import SwiftUI

extension L10n {
    enum Credits {
        static var title: LocalizedStringKey {
            "settings.credits"
        }

        static var version: LocalizedStringKey {
            "credits.version"
        }

        static var appLicence: LocalizedStringKey {
            "credits.app_licence"
        }

        static var upstream: LocalizedStringKey {
            "credits.upstream"
        }

        static var icons: LocalizedStringKey {
            "credits.icons"
        }

        static var bluetoothNames: LocalizedStringKey {
            "credits.bluetooth_names"
        }

        static var readLicence: LocalizedStringKey {
            "credits.read_licence"
        }

        static var licenceTitle: LocalizedStringKey {
            "credits.licence_title"
        }

        /// A plain string: the licence view returns it as text, not as a SwiftUI `Text`.
        static var missing: String {
            String(localized: "credits.missing")
        }
    }
}
```

Create `/tmp/thumbpad-credits-strings.py` and run it from the repository root:

```python
#!/usr/bin/env python3
"""One-off: adds the credits strings, in English and in Simplified Chinese. Run from the repository root."""
import json
from pathlib import Path

STRINGS = {
    "settings.credits": ("Credits", "致谢"),
    "credits.version": ("Version", "版本"),
    "credits.app_licence": (
        "ThumbPad is free and open source under the GNU Affero General Public License, version 3.",
        "ThumbPad 是基于 GNU Affero 通用公共许可证第 3 版发布的自由开源软件。",
    ),
    "credits.upstream": (
        "ThumbPad is built on BT Remote by jqssun, with work contributed by that project's forks.",
        "ThumbPad 基于 jqssun 的 BT Remote 构建，并包含该项目各分支的贡献。",
    ),
    "credits.icons": ("Icons: Material Symbols by Google.", "图标：Google 的 Material Symbols。"),
    "credits.bluetooth_names": (
        "Bluetooth and company names: Bluetooth Numbers Database by Nordic Semiconductor.",
        "蓝牙和公司名称：Nordic Semiconductor 的 Bluetooth Numbers Database。",
    ),
    "credits.read_licence": ("Read the licence", "阅读许可证"),
    "credits.licence_title": ("Licence", "许可证"),
    "credits.missing": ("The licence text is missing from this build.", "此构建中缺少许可证全文。"),
}

path = Path("BTRemote/Localizable.xcstrings")
data = json.loads(path.read_text(encoding="utf-8"))
for key, (english, chinese) in STRINGS.items():
    if key in data["strings"]:
        raise SystemExit(f"{key} already exists")
    data["strings"][key] = {
        "extractionState": "manual",
        "localizations": {
            language: {"stringUnit": {"state": "translated", "value": value}}
            for language, value in (("en", english), ("zh-Hans", chinese))
        },
    }
path.write_text(json.dumps(data, indent=2, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")
print(f"{len(STRINGS)} strings added")
```

- [ ] **Step 4: Add the URLs and the view**

Append after line 36 of `BTRemote/AppSettings.swift` (`instructionsURL`):

```swift
    static let upstreamURL = URL(string: "https://github.com/jqssun/darwin-bt-remote")!
    static let materialSymbolsURL = URL(string: "https://github.com/google/material-design-icons")!
    static let bluetoothNumbersURL = URL(string: "https://github.com/NordicSemiconductor/bluetooth-numbers-database")!
```

Create `BTRemote/CreditsView.swift`:

```swift
import SwiftUI

/// Who made ThumbPad and under which licences. Opened from Settings.
struct CreditsView: View {
    /// "0.0.4 (4)": the marketing version and the build, as TestFlight shows them.
    static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        List {
            Section {
                LabeledContent(L10n.Credits.version, value: Self.version)
            }
            Section {
                Text(L10n.Credits.appLicence)
                NavigationLink {
                    LicenceTextView(text: bundled("ThumbPad-AGPL-3.0"))
                } label: {
                    Text(L10n.Credits.readLicence)
                }
            }
            Section {
                Text(L10n.Credits.upstream)
                Link("github.com/jqssun/darwin-bt-remote", destination: AppSettings.upstreamURL)
            }
            Section {
                Text(L10n.Credits.icons)
                NavigationLink {
                    LicenceTextView(text: bundled("Material-Symbols-Apache-2.0"))
                } label: {
                    Text(L10n.Credits.readLicence)
                }
                Link("github.com/google/material-design-icons", destination: AppSettings.materialSymbolsURL)
            }
            Section {
                Text(L10n.Credits.bluetoothNames)
                NavigationLink {
                    LicenceTextView(text: bundled("Nordic-Bluetooth-Numbers-BSD-3-Clause"))
                } label: {
                    Text(L10n.Credits.readLicence)
                }
                Link("github.com/NordicSemiconductor/bluetooth-numbers-database", destination: AppSettings.bluetoothNumbersURL)
            }
        }
        .navigationTitle(L10n.Credits.title)
    }

    private func bundled(_ name: String) -> String {
        guard
            let url = Bundle.main.url(forResource: name, withExtension: "txt"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return L10n.Credits.missing }
        return text
    }
}

/// A bundled licence text, at reading size and unmodified.
private struct LicenceTextView: View {
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(L10n.Credits.licenceTitle)
    }
}
```

In `BTRemote/SettingsView.swift`, insert this block before the line `            Section(header: Text(L10n.Settings.advanced)) {`:

```swift
            Section {
                NavigationLink {
                    CreditsView()
                } label: {
                    Label(L10n.Credits.title, image: Icon.copyright.image)
                }
            }
```

- [ ] **Step 5: Format**

Run: `swiftformat .` (format in place). Task 8's Swift files come from the plan's code blocks, so they are formatted before `scripts/check.sh` runs its linters.
Expected: `SwiftFormat completed`, with no error line.

- [ ] **Step 6: Check**

Run: `python3 /tmp/thumbpad-credits-strings.py` then `scripts/check.sh`
Expected: `9 strings added`, then the three lines of the Verify command.

- [ ] **Step 7: Commit**

```bash
git add BTRemote/CreditsView.swift BTRemote/L10nCredits.swift BTRemote/SettingsView.swift BTRemote/AppSettings.swift \
  BTRemote/Localizable.xcstrings BTRemoteTests/CreditsTests.swift
git commit -m "feat: add the credits screen with the bundled licence texts"
```

---

### Task 9: README, store metadata and community files

**Goal:** The repository's front page, store metadata and community files describe ThumbPad and point at the new repository.

**Files:**
- Rewrite: `README.md`
- Rewrite: `fastlane/metadata/ios/en-US/name.txt`, `keywords.txt`, `description.txt`
- Create: `fastlane/metadata/ios/en-US/subtitle.txt`, `privacy_url.txt`, `support_url.txt`
- Rewrite: `fastlane/metadata/macos/en-US/name.txt`, `keywords.txt`, `description.txt`
- Create: `fastlane/metadata/macos/en-US/privacy_url.txt`, `support_url.txt`
- Modify: `.github/CODEOWNERS:1`, `.github/SECURITY.md:5`, `.github/SECURITY.md:16`, `.github/SECURITY.md:18`, `.github/ISSUE_TEMPLATE/report.yml:8`

**Acceptance Criteria:**
- [ ] No file outside the allowlist names the upstream identity, and the allowlisted lines attribute the upstream project.
- [ ] The store name is 28 characters and the keywords line is 77 characters, not counting the final newline, as the store counts.
- [ ] `scripts/check.sh` passes with 20 app tests.

**Verify:** `git grep -nE 'jqssun|darwin-bt-remote|BT Remote' -- ':!docs' ':!fastlane/screenshots' ':!*.xcstrings' | cut -c1-110` → lines from `README.md` and `BTRemote/AppSettings.swift` only, each attributing the upstream project

**Steps:**

- [ ] **Step 1: Rewrite `README.md`**

````markdown
# ThumbPad

[![license](https://img.shields.io/badge/License-AGPLv3-blue.svg)](LICENSE)
[![release](https://img.shields.io/github/v/release/froggeric/thumbpad)](https://github.com/froggeric/thumbpad/releases)

**ThumbPad** is a free, open-source app that turns an iPhone into a Bluetooth trackpad, keyboard and media remote for a Mac, a Windows or Linux PC, an Android TV box, a console or a retro box. Nothing is installed on the host: the phone presents itself as a standard [Bluetooth HID](https://www.bluetooth.com/specifications/specs/hid-service-specification/) device, so it works with anything that accepts Bluetooth keyboards and mice.

ThumbPad is built on [BT Remote](https://github.com/jqssun/darwin-bt-remote) by jqssun and carries work from that project's forks, including [nathandaven's](https://github.com/nathandaven/darwin-bt-remote).

## Status

In development. Builds are shared through TestFlight; there is no store listing yet.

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
- `scripts/check.sh` runs the linters and every test suite: the package suite, and the app suite on an iOS simulator and on macOS
- `build.sh` makes release builds
- `python3 scripts/fetch_icons.py` downloads the Material Symbols icons named in `BTRemote/Icon.swift`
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

## Licence

ThumbPad is distributed under the [AGPL-3.0-only](LICENSE), the licence of its upstream project. The upstream author's licence notice applies to that code and is reproduced here:

> AGPL-3.0-only. Commercial license is available upon request.
>
> Bundling this software into closed-source commercial applications, proprietary products, or App Store distributions without an explicit commercial license is copyright infringement.

Icons are [Material Symbols](https://github.com/google/material-design-icons) by Google, under the Apache License 2.0. Bluetooth and company names come from the [Bluetooth Numbers Database](https://github.com/NordicSemiconductor/bluetooth-numbers-database) by Nordic Semiconductor, under the BSD 3-Clause licence. Both licence texts are in `BTRemote/Licences`.
````

- [ ] **Step 2: Rewrite the store metadata and create the iOS subtitle**

Every metadata file, the created ones included, ends with exactly one newline. The lengths in the Acceptance Criteria and in Step 4 exclude that newline, as the store counts.

`fastlane/metadata/ios/en-US/name.txt`: `ThumbPad: Bluetooth Trackpad`
`fastlane/metadata/ios/en-US/subtitle.txt` (new file): `Wireless Mouse & Keyboard`
`fastlane/metadata/ios/en-US/keywords.txt`: `remote,touchpad,pointer,media,presenter,clicker,hid,pc,mac,tv,mousepad,slides`
`fastlane/metadata/ios/en-US/privacy_url.txt`: `https://froggeric.github.io/thumbpad/privacy/`
`fastlane/metadata/ios/en-US/support_url.txt`: `https://github.com/froggeric/thumbpad/issues`

`fastlane/metadata/macos/en-US/description.txt` and `fastlane/metadata/ios/en-US/description.txt`, one paragraph each line:

```text
ThumbPad turns your iPhone, iPad or Mac into a Bluetooth trackpad, keyboard and media remote for your Mac, Windows or Linux PC, Android TV box, console or retro box. Nothing is installed on the computer or TV: pair once in its Bluetooth settings and start.

Trackpad: tap to click, two-finger tap for right click, two-finger scroll, mouse buttons.
Keyboard: live typing, special keys and modifier keys.
Media: play and pause, rewind, fast-forward, volume and mute.
Nearby devices: scan for Bluetooth devices with signal strength and manufacturer information.

ThumbPad is free, with no ads and no in-app purchases. Its source code is published under the AGPL-3.0 licence.
```

`fastlane/metadata/macos/en-US/name.txt`: `ThumbPad: Bluetooth Trackpad`
`fastlane/metadata/macos/en-US/keywords.txt`: the same keywords line
`fastlane/metadata/macos/en-US/privacy_url.txt` and `support_url.txt`: the same two addresses

- [ ] **Step 3: Edit the community files**

`.github/CODEOWNERS` line 1: `*       @jqssun` becomes `*       @froggeric`.

`.github/SECURITY.md`:
- line 5: replace `Please update to the newest version on [App Store](https://apps.apple.com/app/id6778921831) or [GitHub Releases](https://github.com/jqssun/darwin-bt-remote/releases/latest)` with `Please update to the newest version on [GitHub Releases](https://github.com/froggeric/thumbpad/releases/latest)`
- line 16: `https://github.com/jqssun/darwin-bt-remote/security/advisories/new` becomes `https://github.com/froggeric/thumbpad/security/advisories/new`
- line 18: `https://github.com/jqssun/darwin-bt-remote/security` becomes `https://github.com/froggeric/thumbpad/security`

`.github/ISSUE_TEMPLATE/report.yml` line 8: `https://github.com/jqssun/darwin-bt-remote/issues` becomes `https://github.com/froggeric/thumbpad/issues`.

- [ ] **Step 4: Check the lengths**

```bash
wc -c fastlane/metadata/ios/en-US/name.txt fastlane/metadata/ios/en-US/keywords.txt
```

Expected: `29` for the name and `78` for the keywords, each the character count plus the one newline; the store counts 28 and 77.

- [ ] **Step 5: Check and commit**

Run the Verify command.

```bash
git add README.md fastlane/metadata .github
git commit -m "docs: describe ThumbPad in the README, store metadata and community files"
```

---

### Task 10: Privacy policy page

**Goal:** The privacy policy App Store Connect requires is in the repository, with the GitHub Pages workflow that publishes it. The page is deployed when the branch is merged into `main`, and Task 12 checks its address.

**Files:**
- Create: `www/privacy/index.html`
- Create: `.github/workflows/pages.yml`

**Acceptance Criteria:**
- [ ] Pages is enabled for the repository, with the workflow build type, and the branch, with the workflow file, is pushed. The page is first deployed when the branch is merged into `main`; Task 12 checks that its address answers HTTP 200.
- [ ] The policy states that the app collects no data, and the repository has no code that uses the network.

**Verify:** `gh api repos/froggeric/thumbpad/pages --jq '.build_type'; git ls-remote --heads origin phase-1-foundation` → `workflow`, then one line ending in `refs/heads/phase-1-foundation`

**Steps:**

- [ ] **Step 1: Create `www/privacy/index.html`**

```html
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Privacy policy: ThumbPad</title>
<meta name="description" content="ThumbPad does not collect any personal data.">
<style>
  body { max-width: 42rem; margin: 0 auto; padding: 2rem 1.25rem 4rem; font: 17px/1.6 -apple-system, system-ui, sans-serif; color: #1d1d1f; background: #fff; }
  h1 { font-size: 1.75rem; } h2 { font-size: 1.2rem; margin-top: 2rem; }
  a { color: #06c; }
  @media (prefers-color-scheme: dark) { body { color: #f5f5f7; background: #000; } a { color: #64b5ff; } }
</style>
</head>
<body>
<h1>ThumbPad privacy policy</h1>
<p><em>Last updated on 28 December 2026.</em></p>
<p>ThumbPad is a free, open-source app that turns an iPhone, iPad or Mac into a Bluetooth trackpad, keyboard and media remote. This page explains what the app does with data. In short: <strong>ThumbPad does not collect, store or share any personal data.</strong></p>

<h2>No data leaves the device</h2>
<p>ThumbPad sends no analytics, no crash reports, no usage data and no advertising identifiers to anyone. It contains no analytics or advertising software, and it has no accounts, no sign-in, no purchases and no subscriptions.</p>
<p>The only connection the app makes is a direct Bluetooth link to the computer, TV or console it is paired with. What is typed, every pointer movement and every command travels over that link to the paired device only, and the app records none of it.</p>

<h2>Permissions</h2>
<p>iOS and macOS ask for permission the first time the app uses Bluetooth. ThumbPad uses it to pair and to send keyboard, mouse and media input, and to show nearby Bluetooth devices with their signal strength. ThumbPad does not request location access and does not derive a location.</p>
<p>The optional Direct Input mode asks for permission to forward input from hardware devices connected to this device. That input goes to the paired device only, and the app records none of it.</p>

<h2>What the app keeps on the device</h2>
<p>Settings such as pointer speed, scroll speed and gesture assignments, the names given to paired devices, and the Bluetooth name the app advertises. They stay in the app's own storage on the device. They are removed by "Reset" in the app's Settings, or by deleting the app.</p>

<h2>The Apple Watch companion</h2>
<p>The optional Apple Watch companion talks only to the iPhone, over the link between the two devices.</p>

<h2>Third parties</h2>
<p>ThumbPad shares nothing with third parties. When the app is installed through TestFlight or the App Store, Apple handles the installation under its own privacy policy: <a href="https://www.apple.com/legal/privacy/">apple.com/legal/privacy</a>.</p>

<h2>Children</h2>
<p>ThumbPad is not directed at children and, because it collects no data, collects none from children.</p>

<h2>Changes</h2>
<p>If a later version changes what the app does with data, this page will be updated with a new date.</p>

<h2>Contact</h2>
<p>Questions about this policy: <a href="https://github.com/froggeric/thumbpad/issues">github.com/froggeric/thumbpad/issues</a>.</p>
</body>
</html>
```

- [ ] **Step 2: Create `.github/workflows/pages.yml`**

```yaml
name: Publish the privacy policy

on:
  push:
    branches: [main]
    paths: ["www/**", ".github/workflows/pages.yml"]
  workflow_dispatch:

permissions:
  contents: read
  pages: write
  id-token: write

concurrency:
  group: pages
  cancel-in-progress: true

jobs:
  deploy:
    runs-on: ubuntu-latest
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - uses: actions/checkout@v7
      - uses: actions/configure-pages@v6
      - uses: actions/upload-pages-artifact@v5
        with:
          path: www
      - id: deployment
        uses: actions/deploy-pages@v5
```

- [ ] **Step 3: Turn on Pages for the repository**

```bash
gh api -X POST repos/froggeric/thumbpad/pages -f build_type=workflow
```

Expected: a JSON reply that contains `"build_type": "workflow"`. If it answers that Pages needs a paid plan (a private repository on a free plan), stop and ask: either upgrade the plan, or move `www/` to a separate public repository and adjust the two `privacy_url.txt` files to its address.

- [ ] **Step 4: Commit and push the branch**

```bash
git add www .github/workflows/pages.yml
git commit -m "docs: add the privacy policy and publish it with GitHub Pages"
git push -u origin phase-1-foundation
```

GitHub offers a workflow for dispatch only once its file is on the default branch, so `pages.yml` cannot run from this branch and nothing is deployed yet: the first deployment runs when the branch is merged into `main`, which Task 12 does and checks. The branch is pushed here so that the workflow file is on GitHub before that merge, and so that Task 11 can name the address that will be live.

Expected: the push creates `phase-1-foundation` on `origin`, and the Verify command answers `workflow` and one branch line.

- [ ] **Step 5: Check the policy against the code**

```bash
git grep -nE 'URLSession|NWConnection|NWListener|import Network' -- '*.swift'
```

Expected: no output. If any line appears, the policy's first sentence is false: stop and rewrite the policy before going on.

---

### Task 11: On the iPhone and in TestFlight

**Goal:** A ThumbPad build runs on the user's iPhone and is uploaded to TestFlight.

**Files:**
- None committed. `project.yml` already carries the Team ID from Task 7.

**Acceptance Criteria:**
- [ ] A device build of the iOS app succeeds with automatic signing.
- [ ] The user confirms the app named ThumbPad on the iPhone, with icons drawn and the credits screen showing the version.
- [ ] The user confirms the build number shown in TestFlight.

**Verify:** the user's confirmation of the TestFlight build number, and of the same number in Settings › Credits on the iPhone.

**Steps:**

Run this task in the main session, with the user. It has no commit.

- [ ] **Step 1: Build for a device, which registers the App IDs**

```bash
xcodebuild -project BTRemote.xcodeproj -scheme BTRemote -configuration Debug \
  -destination 'generic/platform=iOS' -derivedDataPath .build/DerivedDevice \
  -allowProvisioningUpdates build 2>&1 | grep -E 'BUILD|error:' | tail -3
```

Expected: `** BUILD SUCCEEDED **`. This registers `com.guigand.thumbpad` and its Watch App ID in the team and creates a development profile. If it fails with "no profiles for … were found" or "unable to log in", sign in under Xcode › Settings › Accounts and run it again.

- [ ] **Step 2: The user runs the app on the iPhone**

Xcode: open `BTRemote.xcodeproj`, choose the iPhone as the run destination, press Run. On the iPhone:
- the home screen shows **ThumbPad**;
- the Setup screen, the Remote screen and the Keyboard screen draw their icons (help, play, antenna, refresh, trash; media keys; key glyphs);
- Settings shows a **Credits** row with a © icon, and Credits shows `Version 0.0.4 (4)`.

- [ ] **Step 3: The user creates the App Store Connect record**

App Store Connect › My Apps › the add button › New App. Platform: iOS. Name: `ThumbPad: Bluetooth Trackpad`. Primary language: English (Simplified). Bundle ID: the App ID `com.guigand.thumbpad` registered in Step 1. SKU: `thumbpad-ios`. User access: Full Access. Fill in the privacy policy URL and the support URL from Task 9 metadata files, on the App Information page.

- [ ] **Step 4: The user uploads a build to TestFlight**

Xcode: run destination "Any iOS Device (arm64)", Product › Archive. In the Organizer: Distribute App › App Store Connect › TestFlight Internal Only › automatically manage signing › Upload. The build appears in App Store Connect under TestFlight after processing, which takes minutes.

- [ ] **Step 5: Record the evidence**

Ask the user for the build number TestFlight shows. Expected: `4`, the same number as in Settings › Credits on the iPhone. Install the build from TestFlight on the iPhone and open it once.

---

### Task 12: Phase exit check

**Goal:** The phase's exit criterion is met and evidenced.

**Files:**
- None.

**Acceptance Criteria:**
- [ ] `scripts/check.sh` prints its four lines: lint, 21, 20, 20.
- [ ] The branch is merged into `main` and pushed, and the Pages workflow has run on `main`: triggered by the merge, or dispatched once by hand when the merge did not trigger it.
- [ ] `https://froggeric.github.io/thumbpad/privacy/` answers 200.
- [ ] No old identity outside the attribution lines.
- [ ] `git status --short` prints nothing.
- [ ] The TestFlight build number is recorded.

**Verify:** `scripts/check.sh && curl -s -o /dev/null -w 'privacy page: %{http_code}\n' https://froggeric.github.io/thumbpad/privacy/ && git status --short` → the four check lines, `privacy page: 200`, and no output from `git status`.

**Steps:**

- [ ] **Step 1: Merge the branch into `main` and push it**

```bash
git checkout main
git merge phase-1-foundation
git push origin main
```

Expected: a fast-forward of `main` to the branch head, then a push of `main`. This is the merge the execution skill would otherwise do at the end; if Tasks 3–11 ran in a worktree, run the three commands in the primary checkout, where `main` is checked out. The push adds `www/` and `.github/workflows/pages.yml` to `main`, which triggers the Pages workflow.

- [ ] **Step 2: Wait for the first deployment**

```bash
sleep 30
gh run list --workflow pages.yml --limit 1
```

Expected: one run of "Publish the privacy policy" on `main`. If it prints no run, the merge did not trigger it: run `gh workflow run pages.yml --ref main` once (the file is on the default branch now), then:

```bash
gh run watch --exit-status "$(gh run list --workflow pages.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
curl -s -o /dev/null -w '%{http_code}\n' https://froggeric.github.io/thumbpad/privacy/
```

Expected: the run succeeds, then `200`. The site is published a minute after the run ends: if `curl` answers `404`, wait and run it again.

- [ ] **Step 3: Run the Verify command.**

- [ ] **Step 4: Check for old names.**

```bash
git grep -nE 'jqssun|darwin-bt-remote|BT Remote' -- ':!docs' ':!fastlane/screenshots' ':!*.xcstrings' | cut -c1-110
```

Expected: only the attribution lines in `README.md` and `BTRemote/AppSettings.swift`.

- [ ] **Step 5: List the exit criterion.**

Report, each with its evidence: repository created and pushed; name, icons and credits in place; build on a device; build in TestFlight.

Once `main` is pushed, the macOS workflow (`build-macos-unsigned.yml`) runs if the repository is public or the workflow was re-enabled; check with `gh run list --workflow build-macos-unsigned.yml --limit 3`. `build.yml` runs when a tag is pushed; if one of its runs fails at `xcode-select -s /Applications/Xcode_26.3.app`, the runner image no longer has that Xcode: delete that line in `.github/workflows/build.yml`, the only workflow that has it, so the runner's default Xcode is used.
