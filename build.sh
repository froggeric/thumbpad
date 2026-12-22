#!/usr/bin/env bash
# nix-shell -p xcodegen swiftlint swiftformat xcbeautify --run "unset LD && ./build.sh"

set -e
ci_scripts/ci_post_clone.sh

swiftformat --lint .
swiftlint lint --strict
PROJECT="BTRemote"

# tests: the kit suite runs on its own, the app suite needs the generated project
swift test --package-path BTHIDKit
xcodebuild \
    -project $PROJECT.xcodeproj \
    -scheme $PROJECT \
    -configuration Debug \
    -destination "platform=macOS" \
    -derivedDataPath .build/DerivedData \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    test | xcbeautify

# macOS
xcodebuild \
    -project $PROJECT.xcodeproj \
    -scheme $PROJECT \
    -configuration Release \
    -destination "platform=macOS" \
    -derivedDataPath .build/DerivedData \
    CODE_SIGNING_ALLOWED=NO \
    build | xcbeautify
codesign --force --sign - --entitlements $PROJECT/entitlements.plist .build/DerivedData/Build/Products/Release/$PROJECT.app

# iOS
ios_destination_available() {
    xcodebuild -project $PROJECT.xcodeproj -scheme $PROJECT -showdestinations -sdk iphoneos 2>/dev/null \
        | sed -n '/Available destinations/,/Ineligible destinations/p' \
        | rg -q 'platform:iOS'
}

if ios_destination_available; then
    xcodebuild \
        -project $PROJECT.xcodeproj \
        -scheme $PROJECT \
        -configuration Release \
        -sdk iphoneos \
        -destination "generic/platform=iOS" \
        -derivedDataPath .build/DerivedData \
        CODE_SIGNING_ALLOWED=NO \
        build | xcbeautify
    rm -rf .build/Payload *.ipa
    mkdir -p .build/Payload
    cp -R .build/DerivedData/Build/Products/Release-iphoneos/$PROJECT.app .build/Payload/
    cd .build/
    /usr/bin/zip -qry ../$PROJECT.ipa Payload
else
    echo "iOS platform is not installed, skipping the iOS build and the ipa."
    echo "Install it with: xcodebuild -downloadPlatform iOS"
fi
