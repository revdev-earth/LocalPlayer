import SwiftUI

/// Every pushable destination in the app.
nonisolated enum Route: Hashable {
    case allSongs
    case favorites
    case recentlyAdded
    case playlist(UUID)
    /// Custom album created by the user.
    case album(UUID)
    /// Album detected from file metadata.
    case originalAlbum(name: String, artist: String)
    case artist(String)
    case genre(String)
    case tag(UUID)
    case folder(UUID)
    /// Physical folder songs were imported from.
    case sourceFolder(String)
    /// Browser of a linked folder: its sub-folders and songs.
    case localFolder(String)
    case tags
    case tagFilter

    /// Stable key used to remember the sort order of each screen.
    var storageKey: String {
        switch self {
        case .allSongs: "allSongs"
        case .favorites: "favorites"
        case .recentlyAdded: "recentlyAdded"
        case .playlist(let id): "playlist-\(id)"
        case .album(let id): "album-\(id)"
        case .originalAlbum(let name, let artist): "originalAlbum-\(name)-\(artist)"
        case .artist(let name): "artist-\(name)"
        case .genre(let name): "genre-\(name)"
        case .tag(let id): "tag-\(id)"
        case .folder(let id): "folder-\(id)"
        case .sourceFolder(let path): "sourceFolder-\(path)"
        case .localFolder(let path): "localFolder-\(path)"
        case .tags: "tags"
        case .tagFilter: "tagFilter"
        }
    }

    /// Collections whose songs have a user-defined order.
    var supportsManualOrder: Bool {
        switch self {
        case .favorites, .playlist, .album: true
        default: false
        }
    }

    /// The whole library can be put in a custom order, changed with drag handles.
    var supportsLibraryOrder: Bool { self == .allSongs }

    var defaultSort: TrackSortOption {
        switch self {
        case .favorites, .playlist, .album: .manual
        case .originalAlbum: .album
        case .allSongs, .artist, .genre, .tag, .sourceFolder: .alphabetical
        case .recentlyAdded: .dateAdded
        case .folder, .localFolder, .tags, .tagFilter: .alphabetical
        }
    }
}

struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .folder(let id): FolderDetailView(folderID: id)
        case .localFolder(let path): LocalFolderView(path: path)
        case .tags: TagsListView()
        case .tagFilter: TagFilterView()
        default: CollectionDetailView(route: route)
        }
    }
}

extension View {
    func appNavigationDestinations() -> some View {
        navigationDestination(for: Route.self) { RouteView(route: $0) }
    }
}
