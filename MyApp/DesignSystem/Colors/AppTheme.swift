import SwiftUI

/// Global theme helpers: standard animation and the dark screen background.
enum AppTheme {
    static let animation = Animation.easeInOut(duration: 0.25)
}

extension View {
    /// Full-screen dark background used by every screen.
    func appScreenBackground() -> some View {
        background(AppColors.background.ignoresSafeArea())
    }

    /// Applies the app tint and forces the dark appearance.
    func appTheme() -> some View {
        self
            .tint(AppColors.accent)
            .preferredColorScheme(.dark)
    }
}
