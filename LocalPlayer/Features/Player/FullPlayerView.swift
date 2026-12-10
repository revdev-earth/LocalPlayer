import SwiftUI

/// Full-screen player: cover, title, progress and the main controls.
struct FullPlayerView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    @State private var tint: Color?
    @State private var coverOffset: CGFloat = 0
    @State private var showsEqualizer = false

    /// Horizontal distance (points) of a swipe on the cover that changes the song.
    private let swipeDistance: CGFloat = 70

    var body: some View {
        let player = services.player
        ZStack {
            background
            if let track = player.currentTrack {
                VStack(spacing: 0) {
                    topBar(track: track)
                    Spacer(minLength: AppSpacing.medium)

                    ArtworkView(source: track.artworkSource, cornerRadius: 10, symbol: "music.note")
                        .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                        .padding(.horizontal, AppSpacing.xLarge)
                        .scaleEffect(player.isPlaying ? 1 : 0.92)
                        .animation(.spring(duration: 0.4), value: player.isPlaying)
                        .offset(x: coverOffset)
                        // Swipe the cover left for the next song, right for the previous one.
                        .simultaneousGesture(coverSwipe)

                    Spacer(minLength: AppSpacing.medium)
                    titleRow(track: track)
                        // The text travels with the cover while it is swiped, and fades a little.
                        .offset(x: coverOffset)
                        .opacity(1 - min(abs(coverOffset) / 300, 0.5))
                    PlayerProgressSection()
                    controls
                    SystemVolumeView()
                        .frame(height: 30)
                        .padding(.horizontal, AppSpacing.margin)
                    bottomRow
                }
                .padding(.bottom, AppSpacing.small)
                .task(id: track.id) { await updateTint(for: track) }
            }
        }
        .onChange(of: player.hasCurrentTrack) { _, hasTrack in
            if !hasTrack { dismiss() }
        }
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    if value.translation.height > 120 { dismiss() }
                }
        )
    }

    private var coverSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                coverOffset = value.translation.width * 0.5
            }
            .onEnded { value in
                defer { withAnimation(AppTheme.animation) { coverOffset = 0 } }
                guard abs(value.translation.width) > abs(value.translation.height),
                      abs(value.translation.width) > swipeDistance else { return }
                if value.translation.width < 0 {
                    services.player.next()
                } else {
                    services.player.skipToPreviousTrack()
                }
            }
    }

    // MARK: - Sections

    private var background: some View {
        LinearGradient(
            colors: [(tint ?? AppColors.accentDark).opacity(0.75), AppColors.background],
            startPoint: .top, endPoint: .center
        )
        .background(AppColors.background)
        .ignoresSafeArea()
        .animation(AppTheme.animation, value: tint)
    }

    private func topBar(track: Track) -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Minimize player")

            Spacer()
            VStack(spacing: 1) {
                Text("Playing from")
                    .appFont(.tabLabel)
                    .foregroundStyle(AppColors.textSecondary)
                    .textCase(.uppercase)
                Text(verbatim: sourceName(for: track))
                    .appFont(.secondary, weight: .semibold)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
            }
            Spacer()

            Menu {
                TrackMenuItems(track: track)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, AppSpacing.small)
    }

    private func sourceName(for track: Track) -> String {
        let name = services.player.source.name
        return name.isEmpty ? L10n.string("Queue") : name
    }

    private func titleRow(track: Track) -> some View {
        HStack(spacing: AppSpacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: track.title)
                    .appFont(.collectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(2)
                Text(verbatim: track.artist.artistDisplay)
                    .appFont(.trackTitle, weight: .regular)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            FavoriteButton(isFavorite: track.isFavorite, size: 24) {
                services.favorites.toggle(track)
            }
        }
        .padding(.horizontal, AppSpacing.xLarge)
    }

    private var controls: some View {
        let player = services.player
        return HStack {
            controlButton(
                "shuffle", label: "Shuffle", isActive: player.shuffleEnabled
            ) { player.toggleShuffle() }
            Spacer()
            controlButton("backward.fill", label: "Previous", size: 26) { player.previous() }
            Spacer()
            PrimaryPlayButton(isPlaying: player.isPlaying, size: 64) { player.togglePlayPause() }
            Spacer()
            controlButton("forward.fill", label: "Next", size: 26) { player.next() }
            Spacer()
            controlButton(
                player.repeatMode == .one ? "repeat.1" : "repeat",
                label: "Repeat", isActive: player.repeatMode != .off
            ) { player.cycleRepeatMode() }
        }
        .padding(.horizontal, AppSpacing.xLarge)
        .padding(.vertical, AppSpacing.small)
    }

    private var bottomRow: some View {
        HStack {
            RoutePickerButton()
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .accessibilityLabel("Output device")
            Spacer()
            Button {
                showsEqualizer = true
            } label: {
                Image(systemName: "slider.vertical.3")
                    .font(.system(size: 20))
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Equalizer")
            Spacer()
            Button {
                ui.present(.queue)
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 20))
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Queue")
        }
        .padding(.horizontal, AppSpacing.large)
        .sheet(isPresented: $showsEqualizer) {
            FormSheet(title: "Equalizer") { EqualizerView() }
        }
    }

    private func controlButton(
        _ systemName: String, label: LocalizedStringKey, isActive: Bool = false,
        size: CGFloat = 20, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size))
                .foregroundStyle(isActive ? AppColors.accent : AppColors.textPrimary)
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func updateTint(for track: Track) async {
        guard let path = track.artworkSource.resolvedPaths.first else {
            tint = nil
            return
        }
        tint = await ImageCacheService.shared.averageColor(relativePath: path)
    }
}

/// Slider with elapsed and total time. It owns the clock observation so the rest of the
/// player does not redraw twice per second.
private struct PlayerProgressSection: View {
    @Environment(AppServices.self) private var services
    @State private var scrubFraction: Double?

    var body: some View {
        let clock = services.player.clock
        let elapsed = scrubFraction.map { $0 * clock.duration } ?? clock.currentTime
        VStack(spacing: 0) {
            PlaybackSlider(progress: clock.progress, scrubFraction: $scrubFraction) { fraction in
                services.player.seek(toFraction: fraction)
            }
            HStack {
                Text(verbatim: DurationFormatter.clock(elapsed))
                Spacer()
                Text(verbatim: DurationFormatter.clock(clock.duration))
            }
            .appFont(.time)
            .monospacedDigit()
            .foregroundStyle(AppColors.textSecondary)
        }
        .padding(.horizontal, AppSpacing.xLarge)
    }
}
