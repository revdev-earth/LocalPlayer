import Foundation

nonisolated enum SearchScope: String, CaseIterable, Identifiable, Sendable {
    case all
    case tracks
    case artists
    case albums
    case playlists
    case folders
    case genres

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

    var isEmpty: Bool {
        tracks.isEmpty && artists.isEmpty && albums.isEmpty && customAlbums.isEmpty
            && playlists.isEmpty && folders.isEmpty && genres.isEmpty
    }
}

/// Search that ignores case and accents across songs, artists, albums, playlists,
/// folders and genres.
final class SearchService {
    private let tracks: TrackRepository
    private let library: LibraryService
    private let playlists: PlaylistService
    private let albums: AlbumService
    private let folders: FolderService

    init(tracks: TrackRepository, library: LibraryService, playlists: PlaylistService,
         albums: AlbumService, folders: FolderService) {
        self.tracks = tracks
        self.library = library
        self.playlists = playlists
        self.albums = albums
        self.folders = folders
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

        let trackList = tracks.all().filter { track in
            tokens.allSatisfy { track.searchKey.contains($0) }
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
