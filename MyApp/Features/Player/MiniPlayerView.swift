import SwiftUI

/// Persistent mini player shown above the bottom bar while a song is loaded.
struct MiniPlayerView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var tint: Color?

    var body: some View {
        let player = services.player
        if let track = player.currentTrack {
            HStack(spacing: AppSpacing.medium) {
                ArtworkView(source: track.artworkSource, size: AppSize.miniPlayerArtwork, cornerRadius: 4)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: track.title)
                        .appFont(.miniPlayer)
                        .foregroundStyle(AppColors.textPrimary)
                        .lineLimit(1)
                    Text(verbatim: track.artist.artistDisplay)
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                FavoriteButton(isFavorite: track.isFavorite) {
                    services.favorites.toggle(track)
                }
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(AppColors.textPrimary)
                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
            }
            .padding(.leading, AppSpacing.medium)
            .padding(.trailing, AppSpacing.small)
            .frame(height: AppSize.miniPlayerHeight)
            .background {
                ZStack {
                    AppColors.elevated
                    (tint ?? AppColors.accentDark).opacity(0.35)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .overlay(alignment: .bottom) {
                MiniProgressBar(clock: player.clock)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.bottom, 2)
            }
            .padding(.horizontal, AppSpacing.small)
            .padding(.bottom, AppSpacing.tiny)
            .contentShape(Rectangle())
            .onTapGesture { ui.isPlayerPresented = true }
            .task(id: track.id) { await updateTint(for: track) }
            .animation(AppTheme.animation, value: tint)
            .accessibilityElement(children: .contain)
        }
    }

    private func updateTint(for track: Track) async {
        guard let path = track.artworkSource.resolvedPaths.first else {
            tint = nil
            return
        }
        tint = await ImageCacheService.shared.averageColor(relativePath: path)
    }
}

/// Thin progress line. Reads the clock itself so only this view refreshes while playing.
private struct MiniProgressBar: View {
    let clock: PlaybackClock

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule()
                    .fill(AppColors.textPrimary)
                    .frame(width: proxy.size.width * clock.progress)
            }
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }
}
