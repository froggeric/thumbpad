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
