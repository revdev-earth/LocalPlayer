import Foundation

nonisolated enum SearchScope: String, CaseIterable, Identifiable, Sendable {
    case all
    case tracks
    case artists
    case albums
    case playlists
    case folders
    case genres
    case tags

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .tracks: "Songs"
        case .artists: "Artists"
        case .albums: "Albums"
        case .playlists: "Playlists"
        case .folders: "Folders"
        case .genres: "Genres"
        case .tags: "Tags"
        }
    }
}

struct SearchResults {
    var tracks: [Track] = []
    var artists: [ArtistSummary] = []
    var albums: [AlbumSummary] = []
    var customAlbums: [Album] = []
    var playlists: [Playlist] = []
    var folders: [Folder] = []
    var genres: [GenreSummary] = []
    var tags: [Tag] = []

    var isEmpty: Bool {
        tracks.isEmpty && artists.isEmpty && albums.isEmpty && customAlbums.isEmpty
            && playlists.isEmpty && folders.isEmpty && genres.isEmpty && tags.isEmpty
    }
}

/// Search that ignores case and accents across songs, artists, albums, playlists,
/// folders, genres and tags. Songs also match through their tags.
final class SearchService {
    private let tracks: TrackRepository
    private let library: LibraryService
    private let playlists: PlaylistService
    private let albums: AlbumService
    private let folders: FolderService
    private let tags: TagService

    init(tracks: TrackRepository, library: LibraryService, playlists: PlaylistService,
         albums: AlbumService, folders: FolderService, tags: TagService) {
        self.tracks = tracks
        self.library = library
        self.playlists = playlists
        self.albums = albums
        self.folders = folders
        self.tags = tags
    }

    func search(_ query: String) -> SearchResults {
        let tokens = TextNormalizer.fold(query)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !tokens.isEmpty else { return SearchResults() }

        func matches(_ text: String) -> Bool {
            let folded = TextNormalizer.fold(text)
            return tokens.allSatisfy { folded.contains($0) }
        }

        var results = SearchResults()

        results.tags = tags.all().filter { matches($0.name) }

        var trackList = tracks.all().filter { track in
            tokens.allSatisfy { track.searchKey.contains($0) }
        }
        if !results.tags.isEmpty {
            // Songs reached through a matching tag.
            let known = Set(trackList.map(\.id))
            let viaTags = tags.tracks(withTagIDs: Set(results.tags.map(\.id)), matchAll: false)
            trackList.append(contentsOf: viaTags.filter { !known.contains($0.id) })
        }
        results.tracks = TrackSorter.sort(trackList, by: .alphabetical)

        results.artists = library.artists().filter { matches($0.name) }
        results.albums = library.originalAlbums().filter { matches($0.name) || matches($0.artist) }
        results.genres = library.genres().filter { matches($0.name) }
        results.customAlbums = albums.all().filter { matches($0.name) }
        results.playlists = playlists.all().filter { matches($0.name) }
        results.folders = folders.all().filter { matches($0.name) }
        return results
    }
}
