import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    var id: String { rawValue }

    var locale: Locale {
        switch self {
        case .system:
            .autoupdatingCurrent
        case .english, .simplifiedChinese:
            Locale(identifier: rawValue)
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system:
            L10n.Settings.languageSystem
        case .english:
            L10n.Settings.languageEnglish
        case .simplifiedChinese:
            L10n.Settings.languageSimplifiedChinese
        }
    }

    static var selected: AppLanguage {
        let rawValue = UserDefaults.standard.string(forKey: AppSettings.languageKey) ?? system.rawValue
        return AppLanguage(rawValue: rawValue) ?? .system
    }
}
