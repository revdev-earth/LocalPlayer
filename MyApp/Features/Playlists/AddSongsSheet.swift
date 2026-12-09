import SwiftUI

/// Collects the on-screen frame of every row so a drag can tell which song is under the finger.
private struct RowFramesKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Picks songs from the library to add to a playlist or custom album.
struct AddSongsSheet: View {
    let destination: SongDestination

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var query = ""
    @State private var selection = Set<UUID>()
    @State private var existing = Set<UUID>()
    @State private var allTracks: [Track] = []
    // Drag-to-select: where each visible row is, whether this drag selects or deselects, and the last row reached.
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var dragSelects: Bool?
    @State private var lastDragIndex: Int?

    private var filtered: [Track] {
        let tokens = TextNormalizer.fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return allTracks }
        return allTracks.filter { track in tokens.allSatisfy { track.searchKey.contains($0) } }
    }

    var body: some View {
        FormSheet(
            title: "Add songs",
            confirmTitle: "Add",
            canConfirm: !selection.isEmpty,
            onConfirm: add
        ) {
            VStack(spacing: 0) {
                SearchBar(text: $query, prompt: "Search songs")
                    .padding(.horizontal, AppSpacing.margin)
                    .padding(.vertical, AppSpacing.small)

                if allTracks.isEmpty {
                    EmptyStateView(systemImage: "music.note", title: "Your library is empty",
                                   message: "Import songs first, then add them here.")
                } else {
                    List(filtered, id: \.id) { track in
                        let isInCollection = existing.contains(track.id)
                        let isSelected = selection.contains(track.id)
                        TrackRow(title: track.title, subtitle: track.artist.artistDisplay, artwork: track.artworkSource) {
                            Image(systemName: isInCollection ? "checkmark.circle.fill" : (isSelected ? "checkmark.circle.fill" : "circle"))
                                .font(.system(size: 28))
                                .foregroundStyle(isInCollection ? AppColors.textTertiary : (isSelected ? AppColors.accent : AppColors.textTertiary))
                                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                                .contentShape(Rectangle())
                                // Dragging up or down from the circle selects every song it passes over.
                                .highPriorityGesture(
                                    DragGesture(minimumDistance: 6, coordinateSpace: .global)
                                        .onChanged(handleDrag)
                                        .onEnded { _ in endDrag() }
                                )
                        }
                        .opacity(isInCollection ? 0.5 : 1)
                        .onTapGesture { toggle(track) }
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: RowFramesKey.self, value: [track.id: proxy.frame(in: .global)])
                        })
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                        .listRowInsets(EdgeInsets(top: 0, leading: AppSpacing.margin, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    .onPreferenceChange(RowFramesKey.self) { rowFrames = $0 }
                    .listStyle(.plain)
                }
            }
        }
        .onAppear(perform: load)
    }

    private func toggle(_ track: Track) {
        setSelected(track, !selection.contains(track.id))
    }

    /// Songs already in the collection cannot be selected.
    private func setSelected(_ track: Track, _ selected: Bool) {
        guard !existing.contains(track.id) else { return }
        if selected { selection.insert(track.id) } else { selection.remove(track.id) }
    }

    private func handleDrag(_ value: DragGesture.Value) {
        let list = filtered
        func index(atY y: CGFloat) -> Int? {
            list.firstIndex { track in
                rowFrames[track.id].map { $0.minY <= y && y < $0.maxY } ?? false
            }
        }
        if dragSelects == nil {
            // The first row decides whether the whole drag selects or deselects.
            guard let start = index(atY: value.startLocation.y) else { return }
            dragSelects = !selection.contains(list[start].id)
            lastDragIndex = start
        }
        guard let mode = dragSelects, let last = lastDragIndex, let current = index(atY: value.location.y) else { return }
        // Cover rows skipped when the finger moves fast.
        for position in min(last, current)...max(last, current) {
            setSelected(list[position], mode)
        }
        lastDragIndex = current
    }

    private func endDrag() {
        dragSelects = nil
        lastDragIndex = nil
    }

    private func load() {
        allTracks = TrackSorter.sort(services.tracks.all(), by: .alphabetical)
        switch destination {
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) {
                existing = Set(services.playlists.tracks(in: playlist).map(\.id))
            }
        case .album(let id):
            if let album = services.albums.album(id: id) {
                existing = Set(services.albums.tracks(in: album).map(\.id))
            }
        }
    }

    private func add() {
        // Keep library order for the new songs.
        let ids = allTracks.map(\.id).filter { selection.contains($0) }
        switch destination {
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) {
                services.playlists.add(trackIDs: ids, to: playlist)
                ui.showToast(L10n.format("Added to %@", playlist.name))
            }
        case .album(let id):
            if let album = services.albums.album(id: id) {
                services.albums.add(trackIDs: ids, to: album)
                ui.showToast(L10n.format("Added to %@", album.name))
            }
        }
    }
}
