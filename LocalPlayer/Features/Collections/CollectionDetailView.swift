import SwiftUI

/// What a collection screen shows.
struct CollectionContent {
    var title: String
    var descriptionText = ""
    var kindLabel: LocalizedStringKey
    var artwork: ArtworkSource
    var symbol: String
    var tracks: [Track]
}

/// Shared screen for playlists, custom albums, original albums, artists, genres, tags,
/// favorites, all songs and recently added. Capabilities depend on the route.
struct CollectionDetailView: View {
    let route: Route

    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    @State private var content: CollectionContent?
    @State private var displayed: [Track] = []
    @State private var editMode = EditMode.inactive
    @State private var selection = Set<UUID>()
    @State private var headerColor: Color?
    @AppStorage private var sortRaw: String

    init(route: Route) {
        self.route = route
        _sortRaw = AppStorage(wrappedValue: route.defaultSort.rawValue, "sort.\(route.storageKey)")
    }

    private var sort: TrackSortOption {
        let stored = TrackSortOption(rawValue: sortRaw) ?? route.defaultSort
        return stored == .manual && !supportsManual ? route.defaultSort : stored
    }

    private var supportsManual: Bool { route.supportsManualOrder || route.supportsLibraryOrder }

    /// Drag handles are always visible while the order is custom (outside selection mode).
    private var showsDragHandles: Bool { supportsManual && sort == .manual && !isEditing }

    private var isEditing: Bool { editMode.isEditing }
    private var canReorder: Bool { route.supportsManualOrder && sort == .manual && isEditing }

    private var playlistID: UUID? {
        if case .playlist(let id) = route { return id }
        return nil
    }

    var body: some View {
        Group {
            if let content {
                list(content)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(content?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { editToolbar }
        .environment(\.editMode, $editMode)
        .appScreenBackground()
        .task(id: services.revision.value) { load() }
        .onChange(of: sortRaw) { _, _ in rebuildDisplayed() }
        .onChange(of: editMode) { _, mode in if !mode.isEditing { selection.removeAll() } }
    }

    // MARK: - List

    private func list(_ content: CollectionContent) -> some View {
        List(selection: $selection) {
            if usesCompactHeader {
                compactHeaderRow
            } else {
                headerRow(content)
            }
            if displayed.isEmpty {
                emptyState
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            trackRows
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(alignment: .top) {
            if !usesCompactHeader { gradientBackground }
        }
        .modifier(SystemReorder(onMove: applyReorder))
    }

    /// "All songs" is the whole library, not an album: no cover, just the actions and the list.
    private var usesCompactHeader: Bool { route == .allSongs }

    private var compactHeaderRow: some View {
        HStack(spacing: AppSpacing.small) {
            PrimaryPlayButton(isPlaying: isPlayingThisCollection, size: 44, action: togglePlay)
            Button { start(at: nil, shuffle: true) } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Shuffle play")
            Menu {
                optionsMenu
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options")
            Spacer()
            infoText
                .appFont(.secondary)
                .foregroundStyle(AppColors.textSecondary)
        }
        .padding(.horizontal, AppSpacing.margin)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var gradientBackground: some View {
        let top: Color = (headerColor ?? AppColors.accentDark).opacity(0.55)
        return LinearGradient(colors: [top, AppColors.background], startPoint: .top, endPoint: .bottom)
            .frame(height: 420)
            .ignoresSafeArea()
            .animation(AppTheme.animation, value: headerColor)
    }

    private func headerRow(_ content: CollectionContent) -> some View {
        CollectionHeaderView(
            artwork: content.artwork,
            symbol: content.symbol,
            kindLabel: content.kindLabel,
            title: content.title,
            descriptionText: content.descriptionText,
            info: infoText,
            isPlayingThisCollection: isPlayingThisCollection,
            onAddSongs: addSongsAction,
            onPlay: togglePlay,
            onShuffle: { start(at: nil, shuffle: true) },
            menu: { optionsMenu }
        )
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var moveHandler: ((IndexSet, Int) -> Void)? {
        canReorder ? { source, destination in move(from: source, to: destination) } : nil
    }

    @ViewBuilder
    private var trackRows: some View {
        if #available(iOS 27, *), showsDragHandles {
            // System reorder: long-press a row and drag it; the container reports where it landed.
            ForEach(displayed, id: \.id) { track in
                row(for: track, reorder: .native)
            }
            .reorderable()
            // The reorderable container does not pass the row styling on, so it is repeated here.
            .listRowInsets(EdgeInsets(top: 0, leading: AppSpacing.margin, bottom: 0, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } else {
            ForEach(displayed, id: \.id) { track in
                row(for: track)
            }
            .onMove(perform: moveHandler)
        }
    }

    /// Applies a drop reported by the system reorder: the dragged songs go before `target` (or last).
    private func applyReorder(_ ids: [UUID], before target: UUID?) {
        guard let first = ids.first, first != target,
              let from = displayed.firstIndex(where: { $0.id == first }) else { return }
        let to = target.flatMap { id in displayed.firstIndex(where: { $0.id == id }) } ?? displayed.count
        withAnimation(AppTheme.animation) {
            if route.supportsLibraryOrder {
                displayed.move(fromOffsets: IndexSet(integer: from), toOffset: to)
                services.library.setCustomOrder(displayed.map(\.id))
            } else {
                move(from: IndexSet(integer: from), to: to)
            }
        }
    }

    private func row(for track: Track, reorder native: TrackReorder? = nil) -> some View {
        let onPlay: (() -> Void)? = isEditing ? nil : { start(at: track, shuffle: false) }
        let reorder: TrackReorder? = native ?? (showsDragHandles
            ? TrackReorder { draggedID in
                if route.supportsLibraryOrder {
                    moveInLibrary(draggedID, onto: track.id)
                } else {
                    moveInCollection(draggedID, onto: track.id)
                }
            }
            : nil)
        return TrackListRow(track: track, menuContext: menuContext(for: track), onPlay: onPlay, reorder: reorder)
            .tag(track.id)
            .listRowInsets(EdgeInsets(top: 0, leading: AppSpacing.margin, bottom: 0, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .swipeActions(edge: .leading) {
                Button {
                    services.player.addToQueue(track)
                    ui.showToast(L10n.string("Added to queue"))
                } label: {
                    Label("Add to queue", systemImage: "text.line.last.and.arrowtriangle.forward")
                }
                .tint(AppColors.accent)
            }
    }

    private var infoText: Text {
        let total = displayed.reduce(0) { $0 + $1.duration }
        return Text("\(displayed.count) songs · \(DurationFormatter.total(total))")
    }

    @ViewBuilder
    private var emptyState: some View {
        if addSongsAction != nil {
            EmptyStateView(
                systemImage: "music.note", title: "No songs yet",
                message: "Add songs from your library.",
                actionTitle: "Add songs", action: addSongsAction
            )
        } else {
            EmptyStateView(systemImage: "music.note", title: "No songs here")
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var editToolbar: some ToolbarContent {
        if isEditing {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    TrackBatchMenuItems(
                        trackIDs: displayed.map(\.id).filter { selection.contains($0) },
                        removeFromCollection: batchRemoveAction,
                        removeTitle: removeTitle
                    )
                } label: {
                    Text("Actions (\(selection.count))")
                }
                .disabled(selection.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { editMode = .inactive }
                    .fontWeight(.semibold)
            }
        }
    }

    // MARK: - Options menu

    @ViewBuilder
    private var optionsMenu: some View {
        Menu {
            ForEach(sortOptions) { option in
                Button {
                    sortRaw = option.rawValue
                } label: {
                    if sort == option {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            Label("Sort by", systemImage: "arrow.up.arrow.down")
        }

        Button {
            editMode = .active
        } label: {
            Label(route.supportsManualOrder && sort == .manual ? "Select and reorder" : "Select songs",
                  systemImage: "checkmark.circle")
        }

        Button {
            services.player.playNext(displayed)
            ui.showToast(L10n.string("Will play next"))
        } label: {
            Label("Play next", systemImage: "text.line.first.and.arrowtriangle.forward")
        }
        .disabled(displayed.isEmpty)

        Button {
            services.player.addToQueue(displayed)
            ui.showToast(L10n.string("Added to queue"))
        } label: {
            Label("Add to queue", systemImage: "text.line.last.and.arrowtriangle.forward")
        }
        .disabled(displayed.isEmpty)

        switch route {
        case .playlist(let id):
            Divider()
            Button { ui.present(.editPlaylist(id: id)) } label: { Label("Edit details", systemImage: "pencil") }
            Button {
                if let playlist = services.playlists.playlist(id: id) { services.playlists.duplicate(playlist) }
            } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button { ui.present(.moveFolderItem(type: .playlist, id: id)) } label: {
                Label("Move to folder", systemImage: "folder")
            }
            Button(role: .destructive) { ui.pendingDeletion = .playlist(id) } label: {
                Label("Delete playlist", systemImage: "trash")
            }
        case .album(let id):
            Divider()
            Button { ui.present(.editAlbum(id: id)) } label: { Label("Edit details", systemImage: "pencil") }
            Button { ui.present(.moveFolderItem(type: .album, id: id)) } label: {
                Label("Move to folder", systemImage: "folder")
            }
            Button(role: .destructive) { ui.pendingDeletion = .album(id) } label: {
                Label("Delete album", systemImage: "trash")
            }
        case .tag(let id):
            Divider()
            Button { ui.present(.editTag(id: id)) } label: { Label("Edit tag", systemImage: "pencil") }
            Button(role: .destructive) { ui.pendingDeletion = .tag(id) } label: {
                Label("Delete tag", systemImage: "trash")
            }
        default:
            EmptyView()
        }
    }

    private var sortOptions: [TrackSortOption] {
        TrackSortOption.allCases.filter { $0 != .manual || supportsManual }
    }

    // MARK: - Collection-specific behavior

    private var addSongsAction: (() -> Void)? {
        switch route {
        case .playlist(let id): { ui.present(.addSongs(destination: .playlist(id))) }
        case .album(let id): { ui.present(.addSongs(destination: .album(id))) }
        default: nil
        }
    }

    private var removeTitle: LocalizedStringKey {
        switch route {
        case .playlist: "Remove from this playlist"
        case .album: "Remove from this album"
        case .favorites: "Remove from favorites"
        case .tag: "Remove this tag"
        default: "Remove from this collection"
        }
    }

    private func menuContext(for track: Track) -> TrackMenuContext {
        TrackMenuContext(removeFromCollection: removeAction(for: [track.id]), removeTitle: removeTitle)
    }

    private var batchRemoveAction: (() -> Void)? {
        let ids = Set(selection)
        guard let action = removeAction(for: Array(ids)) else { return nil }
        return {
            action()
            selection.removeAll()
        }
    }

    /// Removes songs from this collection only; the library keeps them.
    private func removeAction(for ids: [UUID]) -> (() -> Void)? {
        let set = Set(ids)
        switch route {
        case .playlist(let id):
            return {
                if let playlist = services.playlists.playlist(id: id) {
                    services.playlists.remove(trackIDs: set, from: playlist)
                }
            }
        case .album(let id):
            return {
                if let album = services.albums.album(id: id) {
                    services.albums.remove(trackIDs: set, from: album)
                }
            }
        case .favorites:
            return { services.favorites.setFavorite(services.tracks.tracks(ids: ids), to: false) }
        case .tag(let id):
            return { services.tags.remove(tagIDs: [id], from: ids) }
        default:
            return nil
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        displayed.move(fromOffsets: source, toOffset: destination)
        switch route {
        case .favorites:
            services.favorites.move(from: source, to: destination)
        case .playlist(let id):
            if let playlist = services.playlists.playlist(id: id) {
                services.playlists.move(in: playlist, from: source, to: destination)
            }
        case .album(let id):
            if let album = services.albums.album(id: id) {
                services.albums.move(in: album, from: source, to: destination)
            }
        default:
            break
        }
    }

    /// Same as `moveInLibrary` for playlists, albums and favorites, whose order is stored per collection.
    private func moveInCollection(_ draggedID: UUID, onto targetID: UUID) {
        guard draggedID != targetID,
              let from = displayed.firstIndex(where: { $0.id == draggedID }),
              let to = displayed.firstIndex(where: { $0.id == targetID }) else { return }
        withAnimation(AppTheme.animation) {
            move(from: IndexSet(integer: from), to: to > from ? to + 1 : to)
        }
    }

    /// Puts the dragged song at the position of the row it was dropped on, and saves the new order.
    private func moveInLibrary(_ draggedID: UUID, onto targetID: UUID) {
        guard draggedID != targetID,
              let from = displayed.firstIndex(where: { $0.id == draggedID }),
              let to = displayed.firstIndex(where: { $0.id == targetID }) else { return }
        withAnimation(AppTheme.animation) {
            displayed.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
        services.library.setCustomOrder(displayed.map(\.id))
    }

    // MARK: - Playback

    private var playbackSource: PlaybackSource {
        PlaybackSource(name: content?.title ?? "", collectionID: playlistID)
    }

    private var isPlayingThisCollection: Bool {
        let player = services.player
        return player.isPlaying && player.source == playbackSource && !displayed.isEmpty
    }

    private func togglePlay() {
        let player = services.player
        if player.source == playbackSource, player.hasCurrentTrack {
            player.togglePlayPause()
        } else {
            start(at: nil, shuffle: false)
        }
    }

    private func start(at track: Track?, shuffle: Bool) {
        guard !displayed.isEmpty else { return }
        if shuffle {
            services.player.play(tracks: displayed, startIndex: Int.random(in: 0..<displayed.count), shuffle: true, source: playbackSource)
        } else if let track {
            services.player.play(track: track, in: displayed, source: playbackSource)
        } else {
            services.player.play(tracks: displayed, startIndex: 0, shuffle: false, source: playbackSource)
        }
    }

    // MARK: - Loading

    private func load() {
        guard let new = makeContent() else {
            dismiss()
            return
        }
        content = new
        rebuildDisplayed()
        Task { await updateHeaderColor(for: new.artwork) }
    }

    private func rebuildDisplayed() {
        guard let content else { return }
        if route.supportsLibraryOrder && sort == .manual {
            displayed = TrackSorter.libraryOrder(content.tracks)
        } else {
            displayed = TrackSorter.sort(content.tracks, by: sort)
        }
    }

    private func updateHeaderColor(for artwork: ArtworkSource) async {
        guard let path = artwork.resolvedPaths.first else {
            headerColor = route == .favorites ? AppColors.accent : nil
            return
        }
        headerColor = await ImageCacheService.shared.averageColor(relativePath: path)
    }

    private func makeContent() -> CollectionContent? {
        switch route {
        case .allSongs:
            let tracks = services.tracks.all()
            return CollectionContent(title: L10n.string("All songs"), kindLabel: "Library",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "music.note", tracks: tracks)
        case .favorites:
            return CollectionContent(title: L10n.string("Favorites"), kindLabel: "Playlist",
                                     artwork: .empty, symbol: "heart.fill", tracks: services.favorites.favorites())
        case .recentlyAdded:
            let tracks = services.tracks.recentlyAdded(limit: 100)
            return CollectionContent(title: L10n.string("Recently added"), kindLabel: "Library",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "clock", tracks: tracks)
        case .playlist(let id):
            guard let playlist = services.playlists.playlist(id: id) else { return nil }
            let tracks = services.playlists.tracks(in: playlist)
            return CollectionContent(title: playlist.name, descriptionText: playlist.descriptionText, kindLabel: "Playlist",
                                     artwork: ArtworkResolver.collection(customPath: playlist.artworkPath, tracks: tracks),
                                     symbol: "music.note.list", tracks: tracks)
        case .album(let id):
            guard let album = services.albums.album(id: id) else { return nil }
            let tracks = services.albums.tracks(in: album)
            return CollectionContent(title: album.name, descriptionText: album.descriptionText, kindLabel: "Custom album",
                                     artwork: ArtworkResolver.collection(customPath: album.artworkPath, tracks: tracks),
                                     symbol: "square.stack", tracks: tracks)
        case .originalAlbum(let name, let artist):
            let tracks = services.library.tracks(forAlbum: name, artist: artist)
            guard !tracks.isEmpty else { return nil }
            return CollectionContent(title: name, descriptionText: artist.artistDisplay, kindLabel: "Album",
                                     artwork: ArtworkResolver.firstCover(of: tracks), symbol: "square.stack", tracks: tracks)
        case .artist(let name):
            let tracks = services.library.tracks(forArtist: name)
            guard !tracks.isEmpty else { return nil }
            return CollectionContent(title: name.artistDisplay, kindLabel: "Artist",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "music.mic", tracks: tracks)
        case .genre(let name):
            let tracks = services.library.tracks(forGenre: name)
            guard !tracks.isEmpty else { return nil }
            return CollectionContent(title: name, kindLabel: "Genre",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "guitars", tracks: tracks)
        case .sourceFolder(let path):
            let tracks = services.library.tracks(inSourceFolder: path)
            guard !tracks.isEmpty else { return nil }
            return CollectionContent(title: path.split(separator: "/").last.map(String.init) ?? path,
                                     kindLabel: "Imported folder",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "folder", tracks: tracks)
        case .tag(let id):
            guard let tag = services.tags.tag(id: id) else { return nil }
            let tracks = services.tags.tracks(withTagIDs: [id], matchAll: false)
            return CollectionContent(title: tag.name, kindLabel: "Tag",
                                     artwork: ArtworkResolver.collage(of: tracks), symbol: "tag", tracks: tracks)
        case .folder, .localFolder, .tags, .tagFilter:
            return nil
        }
    }
}

/// Connects the iOS 27 system reorder to the screen; older systems keep the manual drag handles.
private struct SystemReorder: ViewModifier {
    let onMove: ([UUID], UUID?) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 27, *) {
            content.reorderContainer(for: Track.self, itemID: \.id) { difference in
                switch difference.destination.position {
                case .before(let id): onMove(difference.sources, id)
                case .end: onMove(difference.sources, nil)
                }
            }
        } else {
            content
        }
    }
}
