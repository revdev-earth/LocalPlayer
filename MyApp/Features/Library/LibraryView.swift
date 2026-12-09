import SwiftUI

/// Library: everything organized, with filters, sorting, list/grid and in-library search.
struct LibraryView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var filter = LibraryFilter.all
    @State private var items: [LibraryItem] = []
    @State private var isSearching = false
    @State private var searchText = ""
    @State private var isNamingPlaylist = false
    @State private var newPlaylistName = ""
    @State private var folderToUnlink: String?

    // Remembered between launches.
    @AppStorage("library.viewMode") private var viewModeRaw = LibraryViewMode.list.rawValue
    @AppStorage("library.sort") private var sortRaw = TrackSortOption.dateAdded.rawValue

    private var viewMode: LibraryViewMode { LibraryViewMode(rawValue: viewModeRaw) ?? .list }
    private var sort: TrackSortOption { TrackSortOption(rawValue: sortRaw) ?? .dateAdded }

    /// Sort options that make sense for collections.
    private let sortOptions: [TrackSortOption] = [.dateAdded, .recentlyPlayed, .alphabetical]

    private var visibleItems: [LibraryItem] {
        let tokens = TextNormalizer.fold(searchText).split(whereSeparator: \.isWhitespace).map(String.init)
        let filtered = tokens.isEmpty ? items : items.filter { item in
            let title = TextNormalizer.fold(item.title)
            return tokens.allSatisfy { title.contains($0) }
        }
        let pinned = filtered.filter(\.isPinned)
        var rest = filtered.filter { !$0.isPinned }
        switch sort {
        case .alphabetical:
            rest.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .recentlyPlayed:
            rest.sort { $0.lastPlayedAt > $1.lastPlayedAt }
        default:
            rest.sort { $0.createdAt > $1.createdAt }
        }
        return pinned + rest
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                if isSearching {
                    SearchBar(text: $searchText, prompt: "Search your library", autoFocus: true)
                        .padding(.horizontal, AppSpacing.margin)
                        .padding(.bottom, AppSpacing.small)
                        .transition(.opacity)
                }
                filterChips
                controlsRow
                ScrollView {
                    content
                        .padding(.bottom, AppSpacing.large)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .appScreenBackground()
            .appNavigationDestinations()
        }
        .alert("Name your playlist", isPresented: $isNamingPlaylist) {
            TextField("Name", text: $newPlaylistName)
            Button("Cancel", role: .cancel) {}
            Button("Create", action: createPlaylist)
        }
        .alert("Stop linking this folder?", isPresented: Binding(get: { folderToUnlink != nil }, set: { if !$0 { folderToUnlink = nil } })) {
            Button("Stop linking", role: .destructive) {
                if let name = folderToUnlink { services.library.removeLinkedFolder(named: name) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its songs leave the library. The files in the folder are not touched.")
        }
        .task(id: services.revision.value) { load() }
        .onChange(of: filter) { _, _ in load() }
    }

    // MARK: - Header and controls

    private var header: some View {
        HStack {
            Text("Library")
                .appFont(.screenTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            headerButton("magnifyingglass", label: "Search your library") {
                withAnimation(AppTheme.animation) {
                    isSearching.toggle()
                    if !isSearching { searchText = "" }
                }
            }
            addMenu
        }
        .padding(.horizontal, AppSpacing.margin)
        .padding(.top, AppSpacing.small)
    }

    /// "+" of the library: a playlist (named in a popup) or a folder that can hold playlists.
    private var addMenu: some View {
        Menu {
            Button {
                newPlaylistName = L10n.format("My playlist #%lld", services.playlists.count() + 1)
                isNamingPlaylist = true
            } label: {
                Label("Create playlist", systemImage: "music.note.list")
            }
            Button {
                ui.present(.newFolder(parentID: nil))
            } label: {
                Label("Create folder", systemImage: "folder")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: AppSize.icon))
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Add")
    }

    private func createPlaylist() {
        let name = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        _ = services.playlists.create(name: name, descriptionText: "", trackIDs: [])
    }

    private func headerButton(_ icon: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: AppSize.icon))
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.small) {
                ForEach(LibraryFilter.allCases) { item in
                    FilterChip(title: item.title, isSelected: filter == item) {
                        filter = item
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin)
        }
    }

    private var controlsRow: some View {
        HStack {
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
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(sort.title)
                }
                .appFont(.secondary, weight: .semibold)
                .foregroundStyle(AppColors.textPrimary)
                .frame(minHeight: AppSize.minTouch)
            }
            Spacer()
            Button {
                viewModeRaw = (viewMode == .list ? LibraryViewMode.grid : .list).rawValue
            } label: {
                Image(systemName: viewMode == .list ? "square.grid.2x2" : "list.bullet")
                    .font(.system(size: 18))
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(viewMode == .list ? "Show as grid" : "Show as list")
        }
        .padding(.horizontal, AppSpacing.margin)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        let list = visibleItems
        if list.isEmpty {
            emptyState
        } else if filter == .local {
            // Linked folders open in place as a tree, whatever the list/grid setting is.
            LocalTreeView(roots: list.compactMap { item in
                if case .sourceFolder(let summary) = item { summary } else { nil }
            }) { summary in
                menu(for: .sourceFolder(summary))
            }
        } else if viewMode == .grid {
            ArtworkGrid {
                ForEach(list) { item in
                    NavigationLink(value: item.route) {
                        CollectionCard(title: item.title, subtitle: item.subtitle,
                                       artwork: item.artwork, symbol: item.symbol, isCircle: item.isCircle)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { menu(for: item) }
                }
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(list) { item in
                    NavigationLink(value: item.route) {
                        CollectionRow(title: item.title, subtitle: item.subtitle, artwork: item.artwork,
                                      symbol: item.symbol, artworkSize: 56, isCircle: item.isCircle) {
                            if hasMenu(item) {
                                Menu { menu(for: item) } label: {
                                    Image(systemName: "ellipsis")
                                        .foregroundStyle(AppColors.textSecondary)
                                        .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                                        .contentShape(Rectangle())
                                }
                            }
                        }
                        .padding(.horizontal, AppSpacing.margin)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { menu(for: item) }
                }
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if !searchText.isEmpty {
            EmptyStateView(systemImage: "magnifyingglass", title: "Nothing found")
        } else {
            switch filter {
            case .playlists:
                EmptyStateView(systemImage: "music.note.list", title: "No playlists yet",
                               actionTitle: "Create playlist", action: { ui.present(.newPlaylist(trackIDs: [])) })
            case .albums:
                EmptyStateView(systemImage: "square.stack", title: "No albums yet",
                               message: "Albums from your songs' metadata and your custom albums appear here.",
                               actionTitle: "Create custom album", action: { ui.present(.newAlbum(trackIDs: [])) })
            case .local:
                EmptyStateView(systemImage: "folder.badge.plus", title: "No linked folders yet",
                               message: "Show the app where your songs are: link your music folder to see its folders and divisions here.",
                               actionTitle: "Link music folder", action: { ui.importMode = .folder })
            case .tags:
                EmptyStateView(systemImage: "tag", title: "No tags yet",
                               actionTitle: "Create tag", action: { ui.present(.newTag) })
            case .artists, .all:
                EmptyStateView(systemImage: "music.note", title: "Your library is empty",
                               message: "Show the app where your songs are: link your music folder to get started.",
                               actionTitle: "Link music folder", action: { ui.importMode = .folder })
            }
        }
    }

    private func hasMenu(_ item: LibraryItem) -> Bool {
        switch item {
        case .playlist, .customAlbum, .folder, .tag, .sourceFolder: true
        default: false
        }
    }

    @ViewBuilder
    private func menu(for item: LibraryItem) -> some View {
        switch item {
        case .playlist(let playlist, _, _): PlaylistMenuItems(playlist: playlist)
        case .customAlbum(let album, _, _): AlbumMenuItems(album: album)
        case .folder(let folder, _): FolderMenuItems(folder: folder)
        case .tag(let tag, _): TagMenuItems(tag: tag)
        case .sourceFolder(let summary):
            Button { services.importer.syncLinkedFolders() } label: {
                Label("Sync now", systemImage: "arrow.triangle.2.circlepath")
            }
            Button(role: .destructive) { folderToUnlink = summary.path } label: {
                Label("Stop linking folder", systemImage: "minus.circle")
            }
        default: EmptyView()
        }
    }

    // MARK: - Loading

    private func load() {
        var result: [LibraryItem] = []
        let inFolders = services.folders.itemIDsInFolders()

        func playlistItems() -> [LibraryItem] {
            services.playlists.all().filter { !inFolders.contains($0.id) }.map { playlist in
                let tracks = services.playlists.tracks(in: playlist)
                return .playlist(playlist,
                                 artwork: ArtworkResolver.collection(customPath: playlist.artworkPath, tracks: tracks),
                                 count: tracks.count)
            }
        }
        func albumItems() -> [LibraryItem] {
            let custom: [LibraryItem] = services.albums.all().filter { !inFolders.contains($0.id) }.map { album in
                let tracks = services.albums.tracks(in: album)
                return .customAlbum(album,
                                    artwork: ArtworkResolver.collection(customPath: album.artworkPath, tracks: tracks),
                                    count: tracks.count)
            }
            // A metadata "album" with a single song is just a song: the library does not list loose songs.
            let original = services.library.originalAlbums().filter { $0.trackCount > 1 }
            return custom + original.map { .originalAlbum($0) }
        }
        func folderItems() -> [LibraryItem] {
            services.folders.rootFolders().map { .folder($0, itemCount: services.folders.itemCount(in: $0.id)) }
        }
        func artistItems() -> [LibraryItem] {
            services.library.artists().map { .artist($0) }
        }
        func tagItems() -> [LibraryItem] {
            let counts = services.tags.trackCounts()
            return [.tagFilter] + services.tags.all().map { .tag($0, count: counts[$0.id] ?? 0) }
        }

        switch filter {
        case .all:
            let songCount = services.tracks.count()
            if songCount > 0 {
                result = [.favorites(count: services.favorites.count()), .allSongs(count: songCount)]
            }
            result += playlistItems() + albumItems() + folderItems() + artistItems()
        case .playlists:
            // Virtual folders only group playlists and albums, so they live here with them.
            result = [.favorites(count: services.favorites.count())] + playlistItems() + folderItems()
        case .albums: result = albumItems()
        case .local: result = services.library.linkedRoots().map { .sourceFolder($0) }
        case .artists: result = artistItems()
        case .tags: result = tagItems()
        }
        items = result
    }
}
