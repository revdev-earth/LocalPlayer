import SwiftUI

/// Extra actions that depend on where the song is shown.
struct TrackMenuContext {
    /// Removes the song from the collection being displayed (not from the library).
    var removeFromCollection: (() -> Void)?
    var removeTitle: LocalizedStringKey = "Remove from this collection"
}

/// Song row with the context menu and the "now playing" indicator.
struct TrackListRow: View {
    let track: Track
    var menuContext = TrackMenuContext()
    /// Tapping the row plays it. Pass nil while the list is in selection mode.
    var onPlay: (() -> Void)?

    @Environment(AppServices.self) private var services

    var body: some View {
        let player = services.player
        let isCurrent = player.currentTrack?.id == track.id
        TrackRow(
            title: track.title,
            subtitle: track.artist.artistDisplay,
            artwork: track.artworkSource,
            isCurrent: isCurrent,
            isPlaying: isCurrent && player.isPlaying
        ) {
            TrackMenuButton(track: track, context: menuContext)
        }
        .modifier(OptionalTap(action: onPlay))
        .contextMenu {
            TrackMenuItems(track: track, context: menuContext)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Adds a tap gesture only when there is an action, so list selection keeps working in edit mode.
private struct OptionalTap: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.onTapGesture(perform: action)
        } else {
            content
        }
    }
}

/// The "…" button of a song row.
struct TrackMenuButton: View {
    let track: Track
    var context: TrackMenuContext

    var body: some View {
        Menu {
            TrackMenuItems(track: track, context: context)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppColors.textSecondary)
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("More options")
    }
}
