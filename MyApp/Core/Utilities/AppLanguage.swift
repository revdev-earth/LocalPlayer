import Foundation

/// Languages selectable inside the app. `system` follows the iPhone language.
nonisolated enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case en
    case de
    case es

    static let storageKey = "appLanguage"

    var id: String { rawValue }

    /// Native name shown in the picker (`nil` for system, which is localized by the view).
    var nativeName: String? {
        switch self {
        case .system: nil
        case .en: "English"
        case .de: "Deutsch"
        case .es: "Español"
        }
    }

    var locale: Locale {
        self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
    }

    /// Bundle holding the strings of this language, used for text built outside SwiftUI views.
    var bundle: Bundle {
        guard self != .system,
              let path = Bundle.main.path(forResource: rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return .main }
        return bundle
    }

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }
}

/// Localized strings for code that is not a SwiftUI view (model fallbacks, default names).
nonisolated enum L10n {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, bundle: AppLanguage.current.bundle, comment: "")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: AppLanguage.current.locale, arguments: arguments)
    }
}
