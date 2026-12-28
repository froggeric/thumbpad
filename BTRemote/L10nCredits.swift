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
