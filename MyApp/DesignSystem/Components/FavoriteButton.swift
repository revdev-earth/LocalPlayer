import SwiftUI

/// Heart toggle. The visual stays compact while the touch area is at least 44 × 44 pt.
struct FavoriteButton: View {
    let isFavorite: Bool
    var size: CGFloat = 20
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.system(size: size))
                .foregroundStyle(isFavorite ? AppColors.accent : AppColors.textSecondary)
                .symbolEffect(.bounce, value: isFavorite)
                .frame(minWidth: AppSize.minTouch, minHeight: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isFavorite)
        .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
    }
}
