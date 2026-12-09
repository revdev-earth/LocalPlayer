import Foundation

nonisolated enum TextNormalizer {
    /// Lowercases and strips accents so searches ignore case and diacritics.
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}
