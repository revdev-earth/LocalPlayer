import SwiftUI

/// Search across the whole library.
struct SearchView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    @State private var query = ""
    @State private var scope = SearchScope.all
    @State private var results = SearchResults()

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
                    SearchBar(text: $query, prompt: "Songs, artists, albums…")
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.top, AppSpacing.small)

                if hasQuery { scopeChips }

                ScrollView {
                    if hasQuery {
                        resultsView
                    } else {
                        EmptyStateView(systemImage: "magnifyingglass", title: "Search your library")
                            .padding(.top, AppSpacing.xLarge)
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
        runSearch()
    }

    private func runSearch() {
        results = hasQuery ? services.search.search(query) : SearchResults()
    }
}
