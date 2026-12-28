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
        #else
            #expect(Bundle.main.url(forResource: "Watch4Pad", withExtension: "app", subdirectory: "Watch") == nil)
        #endif
    }
}
