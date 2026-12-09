import SwiftUI

/// Song row: cover, title, artist and a trailing slot (usually the context menu).
struct TrackRow<Trailing: View>: View {
    let title: String
    let subtitle: String
    let artwork: ArtworkSource
    var isCurrent = false
    var isPlaying = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            ArtworkView(source: artwork, size: AppSize.trackArtwork, cornerRadius: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .appFont(.trackTitle)
                    .foregroundStyle(isCurrent ? AppColors.accent : AppColors.textPrimary)
                    .lineLimit(1)
                Text(verbatim: subtitle)
                    .appFont(.secondary)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: AppSpacing.small)
            if isCurrent {
                Image(systemName: "waveform")
                    .font(.system(size: 14))
                    .foregroundStyle(AppColors.accent)
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                    .accessibilityHidden(true)
            }
            trailing()
        }
        .frame(minHeight: AppSize.trackRowHeight)
        .contentShape(Rectangle())
    }
}
