import SwiftUI

/// Search across the whole library. With no query it shows the personal tags as colored cards.
struct SearchView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var query = ""
    @State private var scope = SearchScope.all
    @State private var results = SearchResults()
    @State private var tags: [Tag] = []
    @State private var tagCounts: [UUID: Int] = [:]

    private let previewLimit = 5

    private var hasQuery: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Text("Search")
                        .appFont(.screenTitle)
                        .foregroundStyle(AppColors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    SearchBar(text: $query, prompt: "Songs, artists, albums, tags…")
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.top, AppSpacing.small)

                if hasQuery { scopeChips }

                ScrollView {
                    if hasQuery {
                        resultsView
                    } else {
                        tagBrowser
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .appScreenBackground()
            .appNavigationDestinations()
        }
        .task(id: services.revision.value) { reload() }
        .onChange(of: query) { _, _ in runSearch() }
    }

    // MARK: - Filters

    private var scopeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.small) {
                ForEach(SearchScope.allCases) { item in
                    FilterChip(resource: item.title, isSelected: scope == item) {
                        scope = item
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin)
        }
    }

    // MARK: - Tag browser

    private var tagBrowser: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            if tags.isEmpty {
                EmptyStateView(
                    systemImage: "tag", title: "Browse by your own tags",
                    message: "Create tags like “Slow”, “Workout” or “Bachata” and they will show up here.",
                    actionTitle: "Create tag", action: { ui.present(.newTag) }
                )
            } else {
                SectionHeader(title: "Your tags", actionTitle: "Manage", action: nil)
                ArtworkGrid {
                    ForEach(tags, id: \.id) { tag in
                        NavigationLink(value: Route.tag(tag.id)) {
                            TagCard(name: tag.name, colorHex: tag.color, count: tagCounts[tag.id] ?? 0)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { TagMenuItems(tag: tag) }
                    }
                }
            }
        }
        .padding(.vertical, AppSpacing.medium)
    }

    // MARK: - Results

    @ViewBuilder
    private var resultsView: some View {
        if results.isEmpty {
            EmptyStateView(systemImage: "magnifyingglass", title: "No results",
                           message: "Try another word. Searches ignore case and accents.")
                .padding(.top, AppSpacing.xLarge)
        } else {
            LazyVStack(alignment: .leading, spacing: AppSpacing.small, pinnedViews: []) {
                if show(.tracks), !results.tracks.isEmpty {
                    section("Songs", for: .tracks, count: results.tracks.count) {
                        ForEach(limited(results.tracks), id: \.id) { track in
                            TrackListRow(track: track, onPlay: {
                                services.player.play(
                                    track: track, in: results.tracks,
                                    source: PlaybackSource(name: L10n.string("Search results"), collectionID: nil)
                                )
                            })
                        }
                    }
                }
                if show(.artists), !results.artists.isEmpty {
                    section("Artists", for: .artists, count: results.artists.count) {
                        ForEach(limited(results.artists)) { artist in
                            NavigationLink(value: Route.artist(artist.name)) {
                                ArtistRow(name: artist.name.artistDisplay, subtitle: Text("\(artist.trackCount) songs"),
                                          artwork: artist.artwork) { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if show(.albums), !(results.albums.isEmpty && results.customAlbums.isEmpty) {
                    section("Albums", for: .albums, count: results.albums.count + results.customAlbums.count) {
                        ForEach(limited(results.customAlbums), id: \.id) { album in
                            NavigationLink(value: Route.album(album.id)) {
                                AlbumRow(title: album.name, subtitle: Text("Custom album"),
                                         artwork: ArtworkResolver.collection(customPath: album.artworkPath,
                                                                             tracks: services.albums.tracks(in: album))) { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(limited(results.albums)) { album in
                            NavigationLink(value: Route.originalAlbum(name: album.name, artist: album.artist)) {
                                AlbumRow(title: album.name, subtitle: Text(verbatim: album.artist.artistDisplay),
                                         artwork: album.artwork) { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if show(.playlists), !results.playlists.isEmpty {
                    section("Playlists", for: .playlists, count: results.playlists.count) {
                        ForEach(limited(results.playlists), id: \.id) { playlist in
                            NavigationLink(value: Route.playlist(playlist.id)) {
                                PlaylistRow(title: playlist.name, subtitle: Text("Playlist"),
                                            artwork: ArtworkResolver.collection(customPath: playlist.artworkPath,
                                                                                tracks: services.playlists.tracks(in: playlist))) { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if show(.folders), !results.folders.isEmpty {
                    section("Folders", for: .folders, count: results.folders.count) {
                        ForEach(limited(results.folders), id: \.id) { folder in
                            NavigationLink(value: Route.folder(folder.id)) {
                                FolderRow(title: folder.name, subtitle: Text("Folder")) { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if show(.genres), !results.genres.isEmpty {
                    section("Genres", for: .genres, count: results.genres.count) {
                        ForEach(limited(results.genres)) { genre in
                            NavigationLink(value: Route.genre(genre.name)) {
                                CollectionRow(title: genre.name, subtitle: Text("\(genre.trackCount) songs"),
                                              artwork: genre.artwork, symbol: "guitars") { EmptyView() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if show(.tags), !results.tags.isEmpty {
                    section("Tags", for: .tags, count: results.tags.count) {
                        ForEach(limited(results.tags), id: \.id) { tag in
                            NavigationLink(value: Route.tag(tag.id)) {
                                HStack {
                                    TagChip(name: tag.name, colorHex: tag.color)
                                    Spacer()
                                    Text("\(tagCounts[tag.id] ?? 0) songs")
                                        .appFont(.secondary)
                                        .foregroundStyle(AppColors.textSecondary)
                                }
                                .frame(minHeight: AppSize.minTouch)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin)
            .padding(.vertical, AppSpacing.medium)
        }
    }

    private func show(_ target: SearchScope) -> Bool {
        scope == .all || scope == target
    }

    /// In the "All" scope every section is trimmed; a specific scope shows everything.
    private func limited<Element>(_ list: [Element]) -> [Element] {
        scope == .all ? Array(list.prefix(previewLimit)) : list
    }

    private func section<Content: View>(
        _ title: LocalizedStringKey, for target: SearchScope, count: Int,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.tiny) {
            HStack {
                Text(title)
                    .appFont(.sectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Spacer()
                if scope == .all, count > previewLimit {
                    Button("See all") { scope = target }
                        .appFont(.secondary, weight: .semibold)
                        .foregroundStyle(AppColors.accentLight)
                }
            }
            .padding(.top, AppSpacing.small)
            content()
        }
    }

    // MARK: - Loading

    private func reload() {
        tags = services.tags.all()
        tagCounts = services.tags.trackCounts()
        runSearch()
    }

    private func runSearch() {
        results = hasQuery ? services.search.search(query) : SearchResults()
    }
}
