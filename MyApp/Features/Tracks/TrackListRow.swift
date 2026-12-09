import SwiftUI

/// Extra actions that depend on where the song is shown.
struct TrackMenuContext {
    /// Removes the song from the collection being displayed (not from the library).
    var removeFromCollection: (() -> Void)?
    var removeTitle: LocalizedStringKey = "Remove from this collection"
}

/// Drag-to-reorder support of a row. With `onDrop` the handle starts a drag on long press and
/// the row accepts a dragged song (manual drag and drop, iOS 26 and earlier). Without it the
/// container reorders natively (iOS 27): no handle, the whole row is dragged.
struct TrackReorder {
    /// Called with the id of the dragged song when it is dropped on this row.
    var onDrop: ((UUID) -> Void)?

    /// Reordering is handled by the enclosing container; the row shows no handle.
    static let native = TrackReorder(onDrop: nil)
}

/// Song row with the context menu and the "now playing" indicator.
struct TrackListRow: View {
    let track: Track
    var menuContext = TrackMenuContext()
    /// Tapping the row plays it. Pass nil while the list is in selection mode.
    var onPlay: (() -> Void)?
    /// Shows a drag handle left of the "…" button when the list has a custom order.
    var reorder: TrackReorder?

    @Environment(AppServices.self) private var services
    @State private var isDropTarget = false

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
            HStack(spacing: 0) {
                if reorder?.onDrop != nil { dragHandle }
                TrackMenuButton(track: track, context: menuContext)
            }
        }
        .background(isDropTarget ? AppColors.accent.opacity(0.2) : Color.clear)
        .modifier(ReorderDrop(reorder: reorder, isTargeted: $isDropTarget))
        .modifier(OptionalTap(action: onPlay))
        .contextMenu {
            TrackMenuItems(track: track, context: menuContext)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// Long press lifts the song; drop it on another row to place it there.
    private var dragHandle: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(AppColors.textSecondary)
            .frame(width: AppSize.minTouch, height: AppSize.minTouch)
            .contentShape(Rectangle())
            .draggable(track.id.uuidString) {
                Text(verbatim: track.title)
                    .appFont(.trackTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(AppColors.background, in: RoundedRectangle(cornerRadius: 8))
            }
            .accessibilityLabel("Reorder")
            .accessibilityHint("Touch and hold, then drag to move the song")
    }
}

/// Makes a row accept a dragged song when the list has a custom order.
private struct ReorderDrop: ViewModifier {
    let reorder: TrackReorder?
    @Binding var isTargeted: Bool

    func body(content: Content) -> some View {
        if let onDrop = reorder?.onDrop {
            content.dropDestination(for: String.self) { items, _ in
                guard let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
                onDrop(id)
                return true
            } isTargeted: { isTargeted = $0 }
        } else {
            content
        }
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
