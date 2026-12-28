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
