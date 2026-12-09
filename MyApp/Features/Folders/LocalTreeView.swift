import SwiftUI

/// Linked folders as a tree that opens in place: tapping a folder shows what it holds
/// (sub-folders, then songs) right below it, one level deeper each time.
struct LocalTreeView<RootMenu: View>: View {
    let roots: [SourceFolderSummary]
    @ViewBuilder var rootMenu: (SourceFolderSummary) -> RootMenu

    @Environment(AppServices.self) private var services
    @State private var expanded = Set<String>()

    private let indent: CGFloat = 20

    var body: some View {
        // Reading the revision makes the tree redraw whenever songs or their order change.
        let _ = services.revision.value
        LazyVStack(spacing: 0) {
            ForEach(roots) { root in
                node(root, depth: 0)
            }
        }
        .modifier(SystemReorder(onMove: applyReorder))
    }

    /// A folder row plus, when open, its sub-folders and its songs.
    private func node(_ folder: SourceFolderSummary, depth: Int) -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                folderRow(folder, depth: depth)
                if expanded.contains(folder.path) {
                    ForEach(services.library.localChildren(of: folder.path)) { child in
                        node(child, depth: depth + 1)
                    }
                    songs(in: folder, depth: depth + 1)
                }
            }
        )
    }

    @ViewBuilder
    private func songs(in folder: SourceFolderSummary, depth: Int) -> some View {
        let tracks = services.library.orderedTracks(inSourceFolder: folder.path)
        if #available(iOS 27, *) {
            // System reorder: each folder is its own collection, so songs stay inside their folder.
            ForEach(tracks, id: \.id) { track in
                trackRow(track, siblings: tracks, folder: folder, depth: depth, native: true)
            }
            .reorderable(collectionID: folder.path)
        } else {
            ForEach(tracks, id: \.id) { track in
                trackRow(track, siblings: tracks, folder: folder, depth: depth, native: false)
            }
        }
    }

    @ViewBuilder
    private func folderRow(_ folder: SourceFolderSummary, depth: Int) -> some View {
        let isOpen = expanded.contains(folder.path)
        let row = Button {
            withAnimation(AppTheme.animation) {
                if isOpen { expanded.remove(folder.path) } else { expanded.insert(folder.path) }
            }
        } label: {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .frame(width: 16)
                Image(systemName: "folder.fill")
                    .font(.system(size: AppSize.icon))
                    .foregroundStyle(AppColors.accentLight)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: folder.name)
                        .appFont(.itemTitle)
                        .foregroundStyle(AppColors.textPrimary)
                        .lineLimit(1)
                    Text("\(folder.trackCount) songs")
                        .appFont(.secondary)
                        .foregroundStyle(AppColors.textSecondary)
                }
                Spacer()
            }
            .padding(.leading, CGFloat(depth) * indent)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, AppSpacing.margin)
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")

        if depth == 0 {
            row.contextMenu { rootMenu(folder) }
        } else {
            row
        }
    }

    /// Dropped songs go where the target row is; the folder's custom order is saved.
    private func applyReorder(_ ids: [UUID], before target: UUID?, in folderPath: String) {
        let current = services.library.orderedTracks(inSourceFolder: folderPath).map(\.id)
        let moving = ids.filter(current.contains)
        guard !moving.isEmpty, target.map(current.contains) ?? true else { return }
        var order = current.filter { !moving.contains($0) }
        let index = target.flatMap { order.firstIndex(of: $0) } ?? order.count
        order.insert(contentsOf: moving, at: index)
        guard order != current else { return }
        services.library.setFolderOrder(order)
    }

    /// Manual drag and drop, used before iOS 27.
    private func moveInFolder(_ draggedID: UUID, onto targetID: UUID, siblings: [Track]) {
        guard draggedID != targetID,
              let from = siblings.firstIndex(where: { $0.id == draggedID }),
              let to = siblings.firstIndex(where: { $0.id == targetID }) else { return }
        var ids = siblings.map(\.id)
        ids.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        services.library.setFolderOrder(ids)
    }

    private func trackRow(_ track: Track, siblings: [Track], folder: SourceFolderSummary, depth: Int, native: Bool) -> some View {
        let reorder: TrackReorder = native
            ? .native
            : TrackReorder { draggedID in moveInFolder(draggedID, onto: track.id, siblings: siblings) }
        return TrackListRow(track: track, onPlay: {
            services.player.play(track: track, in: siblings, source: PlaybackSource(name: folder.name, collectionID: nil))
        }, reorder: reorder)
        .padding(.leading, AppSpacing.margin + CGFloat(depth) * indent)
    }
}

/// Connects the iOS 27 system reorder to the tree; older systems keep the manual drag handles.
private struct SystemReorder: ViewModifier {
    let onMove: ([UUID], UUID?, String) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 27, *) {
            content.reorderContainer(for: Track.self, itemID: \.id, in: String.self) { difference in
                let folder = difference.destination.collectionID
                switch difference.destination.position {
                case .before(let id): onMove(difference.sources, id, folder)
                case .end: onMove(difference.sources, nil, folder)
                }
            }
        } else {
            content
        }
    }
}
