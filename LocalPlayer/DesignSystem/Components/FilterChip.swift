import SwiftUI

/// Horizontal filter pill (Spotify-style).
struct FilterChip: View {
    private let title: Text
    let isSelected: Bool
    let action: () -> Void

    init(title: LocalizedStringKey, isSelected: Bool, action: @escaping () -> Void) {
        self.title = Text(title)
        self.isSelected = isSelected
        self.action = action
    }

    init(resource: LocalizedStringResource, isSelected: Bool, action: @escaping () -> Void) {
        self.title = Text(resource)
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            title
                .appFont(.filter)
                .foregroundStyle(isSelected ? Color.white : AppColors.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: AppSize.filterHeight)
                .background(isSelected ? AppColors.accent : AppColors.card, in: Capsule())
                .frame(minHeight: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(AppTheme.animation, value: isSelected)
    }
}
