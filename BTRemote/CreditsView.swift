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
