import Foundation

/// The user's language preference for FlyBy's interface.
///
/// `.system` follows the macOS system language; `.chinese` / `.english` are
/// explicit overrides. Persisted in `FlyByPreferences`.
public enum AppLanguage: String, Codable, CaseIterable, Equatable, Sendable {
    case system
    case chinese
    case english
}

/// The concrete language the UI renders in, after resolving `AppLanguage`
/// against the system locale. There is deliberately no `.system` case here —
/// a resolved language is always one real language.
public enum ResolvedLanguage: String, Equatable, Sendable {
    case chinese
    case english
}

/// Pure resolution of a language preference against the system language code.
///
/// The system language code is injected (rather than read from `Locale` here)
/// so the rule is fully unit-testable with no system dependency.
public enum LanguageResolver {
    public static func resolve(_ preference: AppLanguage, systemLanguageCode: String) -> ResolvedLanguage {
        switch preference {
        case .chinese:
            return .chinese
        case .english:
            return .english
        case .system:
            return systemLanguageCode.lowercased().hasPrefix("zh") ? .chinese : .english
        }
    }
}
