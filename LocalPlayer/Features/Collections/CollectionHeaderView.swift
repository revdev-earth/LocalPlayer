import SwiftUI

/// Top of a playlist / album / artist screen: moderate cover, name, info and the main actions.
struct CollectionHeaderView<MenuContent: View>: View {
    let artwork: ArtworkSource
    let symbol: String
    let kindLabel: LocalizedStringKey
    let title: String
    let descriptionText: String
    let info: Text
    let isPlayingThisCollection: Bool
    var onAddSongs: (() -> Void)?
    let onPlay: () -> Void
    let isShuffleOn: Bool
    let onShuffle: () -> Void
    @ViewBuilder var menu: () -> MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            ArtworkView(source: artwork, size: 190, cornerRadius: AppSize.cardRadius, symbol: symbol)
                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.small)

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: title)
                    .appFont(.collectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(3)
                if !descriptionText.isEmpty {
                    Text(verbatim: descriptionText)
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(3)
                }
                HStack(spacing: 4) {
                    Text(kindLabel)
                    Text(verbatim: "·")
                    info
                }
                .appFont(.secondary)
                .foregroundStyle(AppColors.textSecondary)
            }

            HStack(spacing: AppSpacing.small) {
                if let onAddSongs {
                    iconButton("plus", label: "Add songs", action: onAddSongs)
                }
                Menu {
                    menu()
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("More options")

                Spacer()

                iconButton("shuffle", label: "Shuffle", isActive: isShuffleOn, action: onShuffle)
                PrimaryPlayButton(isPlaying: isPlayingThisCollection, action: onPlay)
            }
        }
        .padding(.horizontal, AppSpacing.margin)
        .padding(.bottom, AppSpacing.small)
    }

    private func iconButton(_ systemName: String, label: LocalizedStringKey, isActive: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isActive ? AppColors.accent : AppColors.textSecondary)
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
