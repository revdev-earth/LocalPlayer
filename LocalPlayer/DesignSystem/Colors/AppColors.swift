import SwiftUI

extension Color {
    /// Creates a color from a 24-bit RGB hex value (e.g. `0x3478F6`).
    nonisolated init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// Creates a color from a string such as `#3478F6` or `3478F6`.
    nonisolated init?(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "#")).uppercased()
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        self.init(hex: value)
    }
}

/// Central design tokens for every color used in the app.
/// Screens must never define colors inline.
enum AppColors {
    // Surfaces
    static let background = Color(hex: 0x121212)
    static let backgroundSecondary = Color(hex: 0x181818)
    static let card = Color(hex: 0x242424)
    static let elevated = Color(hex: 0x303030)

    // Blues
    static let accent = Color(hex: 0x3478F6)
    static let accentLight = Color(hex: 0x60A5FA)
    static let accentDark = Color(hex: 0x174EA6)

    // Text
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0xB3B3B3)
    static let textTertiary = Color(hex: 0x858585)

    // Lines
    static let separator = Color(hex: 0x2A2A2A)

    // Semantic
    static let destructive = Color(hex: 0xFF5A5F)

    /// Colors offered when creating a tag. Stored on `Tag.color` as hex strings.
    static let tagPalette: [String] = [
        "#3478F6", "#8E5CF6", "#E0559B", "#E5484D",
        "#F5873B", "#E8B93A", "#3FB57A", "#2BA8A4"
    ]

    static func tag(_ hex: String) -> Color {
        Color(hexString: hex) ?? accent
    }
}
