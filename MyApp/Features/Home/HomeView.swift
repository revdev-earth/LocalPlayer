import SwiftUI

/// Home: quick access to favorites and recents, built only from the personal library.
struct HomeView: View {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui

    private struct PlaylistCardData: Identifiable {
        let playlist: Playlist
        let artwork: ArtworkSource
        let count: Int
        var id: UUID { playlist.id }
    }

    private struct AlbumCardData: Identifiable {
        let album: Album
        let artwork: ArtworkSource
        let count: Int
        var id: UUID { album.id }
    }

    @State private var isLoaded = false
    @State private var hasSongs = false
    @State private var playlists: [PlaylistCardData] = []
    @State private var recentPlaylists: [PlaylistCardData] = []
    @State private var albums: [AlbumCardData] = []
    @State private var recentlyPlayed: [Track] = []
    @State private var recentlyAdded: [Track] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                    header

                    if isLoaded && !hasSongs {
                        EmptyStateView(
                            systemImage: "music.note.house", title: "Your music lives here",
                            message: "Show the app where your songs are: link your music folder and it stays in sync. Everything stays on this device.",
                            actionTitle: "Link music folder", action: { ui.importMode = .folder }
                        )
                    } else {
                        quickAccess
                        if !recentlyPlayed.isEmpty {
                            trackCarousel(title: "Recently listened", sourceName: L10n.string("Recently listened"), tracks: recentlyPlayed)
                        }
                        if !playlists.isEmpty { playlistCarousel }
                        if !albums.isEmpty { albumCarousel }
                        if !recentlyAdded.isEmpty {
                            trackCarousel(title: "Recently added", sourceName: L10n.string("Recently added"),
                                          tracks: recentlyAdded, seeAll: .recentlyAdded)
                        }
                    }
                }
                .padding(.vertical, AppSpacing.small)
            }
            .toolbar(.hidden, for: .navigationBar)
            .appScreenBackground()
            .appNavigationDestinations()
        }
        .task(id: services.revision.value) { load() }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("Home")
                .appFont(.screenTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                ui.present(.settings)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: AppSize.icon))
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(width: AppSize.minTouch, height: AppSize.minTouch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, AppSpacing.margin)
    }

    // MARK: - Quick access

    private var quickAccess: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: AppSpacing.small), GridItem(.flexible(), spacing: AppSpacing.small)],
            spacing: AppSpacing.small
        ) {
            NavigationLink(value: Route.favorites) {
                QuickTile(title: "Favorites") {
                    ZStack {
                        LinearGradient(colors: [AppColors.accentDark, AppColors.accentLight],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        Image(systemName: "heart.fill").foregroundStyle(.white)
                    }
                }
            }
            NavigationLink(value: Route.allSongs) {
                QuickTile(title: "All songs") {
                    ZStack {
                        AppColors.elevated
                        Image(systemName: "music.note").foregroundStyle(AppColors.accentLight)
                    }
                }
            }
            ForEach(recentPlaylists) { item in
                NavigationLink(value: Route.playlist(item.id)) {
                    QuickTile(titleVerbatim: item.playlist.name) {
                        ArtworkView(source: item.artwork, cornerRadius: 0, symbol: "music.note.list")
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, AppSpacing.margin)
    }

    // MARK: - Carousels

    private func trackCarousel(title: LocalizedStringKey, sourceName: String, tracks: [Track], seeAll: Route? = nil) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            if let seeAll {
                NavigationLink(value: seeAll) {
                    HStack {
                        Text(title).appFont(.sectionTitle).foregroundStyle(AppColors.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(AppColors.textSecondary)
                    }
                    .padding(.horizontal, AppSpacing.margin)
                }
                .buttonStyle(.plain)
            } else {
                SectionHeader(title: title)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: AppSpacing.medium) {
                    ForEach(tracks, id: \.id) { track in
                        Button {
                            services.player.play(
                                track: track, in: tracks,
                                source: PlaybackSource(name: sourceName, collectionID: nil)
                            )
                        } label: {
                            CollectionCard(title: track.title, subtitle: Text(verbatim: track.artist.artistDisplay), artwork: track.artworkSource)
                                .frame(width: AppSize.carouselArtwork)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { TrackMenuItems(track: track) }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
            }
        }
    }

    private var playlistCarousel: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            SectionHeader(title: "Playlists")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: AppSpacing.medium) {
                    ForEach(playlists) { item in
                        NavigationLink(value: Route.playlist(item.id)) {
                            CollectionCard(title: item.playlist.name, subtitle: Text("\(item.count) songs"),
                                           artwork: item.artwork, symbol: "music.note.list")
                                .frame(width: AppSize.carouselArtwork)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { PlaylistMenuItems(playlist: item.playlist) }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
            }
        }
    }

    private var albumCarousel: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            SectionHeader(title: "Custom albums")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: AppSpacing.medium) {
                    ForEach(albums) { item in
                        NavigationLink(value: Route.album(item.id)) {
                            CollectionCard(title: item.album.name, subtitle: Text("\(item.count) songs"),
                                           artwork: item.artwork, symbol: "square.stack")
                                .frame(width: AppSize.carouselArtwork)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { AlbumMenuItems(album: item.album) }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
            }
        }
    }

    // MARK: - Loading

    private func load() {
        hasSongs = services.tracks.count() > 0
        isLoaded = true

        func card(_ playlist: Playlist) -> PlaylistCardData {
            let tracks = services.playlists.tracks(in: playlist)
            return PlaylistCardData(
                playlist: playlist,
                artwork: ArtworkResolver.collection(customPath: playlist.artworkPath, tracks: tracks),
                count: tracks.count
            )
        }
        recentPlaylists = services.playlists.recentlyPlayed(limit: 4).map(card)
        playlists = services.playlists.all().prefix(12).map(card)
        albums = services.albums.all().prefix(12).map { album in
            let tracks = services.albums.tracks(in: album)
            return AlbumCardData(
                album: album,
                artwork: ArtworkResolver.collection(customPath: album.artworkPath, tracks: tracks),
                count: tracks.count
            )
        }
        recentlyPlayed = services.history.recentlyPlayedTracks(limit: 12)
        recentlyAdded = services.tracks.recentlyAdded(limit: 12)
    }
}

/// Compact tile of the quick-access grid.
private struct QuickTile<Cover: View>: View {
    private let title: Text
    @ViewBuilder private let cover: () -> Cover

    init(title: LocalizedStringKey, @ViewBuilder cover: @escaping () -> Cover) {
        self.title = Text(title)
        self.cover = cover
    }

    init(titleVerbatim: String, @ViewBuilder cover: @escaping () -> Cover) {
        self.title = Text(verbatim: titleVerbatim)
        self.cover = cover
    }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            cover()
                .frame(width: 52, height: 52)
                .clipped()
            title
                .appFont(.itemTitle, weight: .semibold)
                .foregroundStyle(AppColors.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(height: 52)
        .background(AppColors.card, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contentShape(Rectangle())
    }
}
