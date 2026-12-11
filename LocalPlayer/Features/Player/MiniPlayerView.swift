import SwiftUI

/// Persistent mini player shown above the bottom bar while a song is loaded.
struct MiniPlayerView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var tint: Color?
    @State private var dragOffset: CGFloat = 0
    /// Position chosen on the progress line while the finger is on it. Nil when not scrubbing.
    @State private var scrubFraction: Double?

    /// Horizontal distance (points) that counts as a swipe.
    private let swipeDistance: CGFloat = 60

    private func isHorizontal(_ value: DragGesture.Value) -> Bool {
        abs(value.translation.width) > abs(value.translation.height)
    }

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
                MiniProgressBar(clock: player.clock, scrubFraction: $scrubFraction) { fraction in
                    player.seek(toFraction: fraction)
                }
                .padding(.horizontal, AppSpacing.medium)
            }
            .padding(.horizontal, AppSpacing.small)
            .padding(.bottom, AppSpacing.tiny)
            .offset(x: dragOffset)
            .contentShape(Rectangle())
            .onTapGesture { ui.isPlayerPresented = true }
            // Swipe left for the next song, right for the previous one, up to open the full player.
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in
                        // A drag that started on the progress line moves the song position, not the song.
                        guard scrubFraction == nil, isHorizontal(value) else { return }
                        dragOffset = value.translation.width * 0.4
                    }
                    .onEnded { value in
                        defer { withAnimation(AppTheme.animation) { dragOffset = 0 } }
                        guard scrubFraction == nil else { return }
                        // Swipe up opens the full player, like tapping the card.
                        if !isHorizontal(value), value.translation.height < -swipeDistance {
                            ui.isPlayerPresented = true
                            return
                        }
                        guard isHorizontal(value), abs(value.translation.width) > swipeDistance else { return }
                        if value.translation.width < 0 { player.next() } else { player.skipToPreviousTrack() }
                    }
            )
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

/// Progress line that can be dragged in place after holding it for a moment, so a stray tap
/// next to the bottom bar never moves the song. Its touch area is a band taller than the line
/// so it is easy to catch, and it reads the clock itself so only this view refreshes while playing.
private struct MiniProgressBar: View {
    let clock: PlaybackClock
    @Binding var scrubFraction: Double?
    let onSeek: (Double) -> Void

    /// Height of the band that catches the finger, measured up from the bottom edge of the card.
    private let touchHeight: CGFloat = 22
    /// How long the finger has to rest on the band before it can move the song.
    private let holdDuration: Double = 0.25
    /// Movement (points) after the hold that counts as dragging.
    private let dragThreshold: CGFloat = 4

    /// True from the end of the hold until the finger lifts or the system cancels the touch.
    @GestureState private var isHolding = false
    @State private var hasDragged = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let isScrubbing = scrubFraction != nil
            let fraction = scrubFraction ?? clock.progress
            // The line keeps its thickness. Scrubbing only changes its colour and shows the knob.
            let lineHeight: CGFloat = 2

            ZStack(alignment: .bottomLeading) {
                Color.clear
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(height: lineHeight)
                Capsule()
                    .fill(isScrubbing ? AppColors.accentLight : AppColors.textPrimary)
                    .frame(width: width * fraction, height: lineHeight)
                if isScrubbing {
                    Circle()
                        .fill(AppColors.textPrimary)
                        .frame(width: 14, height: 14)
                        .offset(x: width * fraction - 7, y: 6)
                    Text(verbatim: "\(DurationFormatter.clock(fraction * clock.duration)) / \(DurationFormatter.clock(clock.duration))")
                        .appFont(.time)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .foregroundStyle(AppColors.textPrimary)
                        .padding(.horizontal, AppSpacing.small)
                        .padding(.vertical, AppSpacing.tiny)
                        .background(AppColors.elevated, in: Capsule())
                        .fixedSize()
                        .position(x: min(max(width * fraction, 50), width - 50), y: -14)
                }
            }
            .padding(.bottom, 2)
            .contentShape(Rectangle())
            // A plain tap fails the hold and reaches the card, which opens the full player.
            .gesture(
                LongPressGesture(minimumDuration: holdDuration)
                    .sequenced(before: DragGesture(minimumDistance: 0))
                    .updating($isHolding) { value, state, _ in
                        if case .second = value { state = true }
                    }
                    .onChanged { value in
                        guard case .second(true, let drag) = value else { return }
                        if let drag, hasDragged || abs(drag.translation.width) > dragThreshold {
                            hasDragged = true
                            scrubFraction = min(max(drag.location.x / width, 0), 1)
                        } else {
                            scrubFraction = clock.progress
                        }
                    }
                    .onEnded { value in
                        // Holding without moving leaves the song where it was.
                        guard hasDragged, case .second(true, let drag?) = value else { return }
                        onSeek(min(max(drag.location.x / width, 0), 1))
                    }
            )
            // Also runs when the gesture is cancelled, where onEnded is not called.
            .onChange(of: isHolding) { _, holding in
                guard !holding else { return }
                scrubFraction = nil
                hasDragged = false
            }
            .animation(.easeOut(duration: 0.12), value: isScrubbing)
            .sensoryFeedback(.selection, trigger: isScrubbing)
        }
        .frame(height: touchHeight)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue(Text(verbatim: DurationFormatter.clock(clock.currentTime)))
        .accessibilityAdjustableAction { direction in
            guard clock.duration > 0 else { return }
            let step = 10 / clock.duration
            onSeek(min(max(clock.progress + (direction == .increment ? step : -step), 0), 1))
        }
    }
}
