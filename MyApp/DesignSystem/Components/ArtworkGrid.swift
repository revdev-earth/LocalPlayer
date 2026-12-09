import SwiftUI

/// Adaptive grid of cover cards. Uses `LazyVGrid` so large libraries stay fluid.
struct ArtworkGrid<Content: View>: View {
    var spacing: CGFloat = AppSpacing.medium
    @ViewBuilder var content: () -> Content

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: AppSize.gridArtworkMinimum), spacing: spacing, alignment: .top)],
            alignment: .leading,
            spacing: AppSpacing.large
        ) {
            content()
        }
        .padding(.horizontal, AppSpacing.margin)
    }
}

/// Cover with a title and secondary line, used in grids and horizontal carousels.
struct CollectionCard: View {
    let title: String
    let subtitle: Text?
    let artwork: ArtworkSource
    var symbol: String = "music.note"
    var isCircle = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            ArtworkView(source: artwork, cornerRadius: isCircle ? 1000 : AppSize.cardRadius, symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .appFont(.itemTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
                if let subtitle {
                    subtitle
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: isCircle ? .center : .leading)
        }
        .contentShape(Rectangle())
    }
}
