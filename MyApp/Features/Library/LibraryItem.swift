import SwiftUI

/// One entry of the Library screen.
enum LibraryItem: Identifiable {
    case favorites(count: Int)
    case allSongs(count: Int)
    case playlist(Playlist, artwork: ArtworkSource, count: Int)
    case customAlbum(Album, artwork: ArtworkSource, count: Int)
    case originalAlbum(AlbumSummary)
    case folder(Folder, itemCount: Int)
    case sourceFolder(SourceFolderSummary)
    case artist(ArtistSummary)
    case tag(Tag, count: Int)
    case tagFilter

    var id: String {
        switch self {
        case .favorites: "favorites"
        case .allSongs: "allSongs"
        case .playlist(let playlist, _, _): "playlist-\(playlist.id)"
        case .customAlbum(let album, _, _): "album-\(album.id)"
        case .originalAlbum(let summary): "original-\(summary.id)"
        case .folder(let folder, _): "folder-\(folder.id)"
        case .sourceFolder(let summary): "source-\(summary.id)"
        case .artist(let summary): "artist-\(summary.id)"
        case .tag(let tag, _): "tag-\(tag.id)"
        case .tagFilter: "tagFilter"
        }
    }

    /// Pinned shortcuts stay on top whatever the sort order is.
    var isPinned: Bool {
        switch self {
        case .favorites, .allSongs, .tagFilter: true
        default: false
        }
    }

    var route: Route {
        switch self {
        case .favorites: .favorites
        case .allSongs: .allSongs
        case .playlist(let playlist, _, _): .playlist(playlist.id)
        case .customAlbum(let album, _, _): .album(album.id)
        case .originalAlbum(let summary): .originalAlbum(name: summary.name, artist: summary.artist)
        case .folder(let folder, _): .folder(folder.id)
        case .sourceFolder(let summary): .localFolder(summary.path)
        case .artist(let summary): .artist(summary.name)
        case .tag(let tag, _): .tag(tag.id)
        case .tagFilter: .tagFilter
        }
    }

    var title: String {
        switch self {
        case .favorites: L10n.string("Favorites")
        case .allSongs: L10n.string("All songs")
        case .playlist(let playlist, _, _): playlist.name
        case .customAlbum(let album, _, _): album.name
        case .originalAlbum(let summary): summary.name
        case .folder(let folder, _): folder.name
        case .sourceFolder(let summary): summary.name
        case .artist(let summary): summary.name.artistDisplay
        case .tag(let tag, _): tag.name
        case .tagFilter: L10n.string("Combine tags")
        }
    }

    var subtitle: Text {
        switch self {
        case .favorites(let count): Text("Playlist · \(count) songs")
        case .allSongs(let count): Text("Library · \(count) songs")
        case .playlist(_, _, let count): Text("Playlist · \(count) songs")
        case .customAlbum(_, _, let count): Text("Custom album · \(count) songs")
        case .originalAlbum(let summary): Text("Album · \(summary.artist.artistDisplay)")
        case .folder(_, let count): Text("Folder · \(count) items")
        case .sourceFolder(let summary):
            summary.parentPath.isEmpty
                ? Text("Linked folder · \(summary.trackCount) songs")
                : Text("\(summary.parentPath) · \(summary.trackCount) songs")
        case .artist(let summary): Text("Artist · \(summary.trackCount) songs")
        case .tag(_, let count): Text("Tag · \(count) songs")
        case .tagFilter: Text("Find songs with several tags")
        }
    }

    var artwork: ArtworkSource {
        switch self {
        case .playlist(_, let artwork, _), .customAlbum(_, let artwork, _): artwork
        case .originalAlbum(let summary): summary.artwork
        case .sourceFolder(let summary): summary.artwork
        case .artist(let summary): summary.artwork
        default: .empty
        }
    }

    var symbol: String {
        switch self {
        case .favorites: "heart.fill"
        case .allSongs: "music.note"
        case .playlist: "music.note.list"
        case .customAlbum, .originalAlbum: "square.stack"
        case .folder: "folder.fill"
        case .sourceFolder: "folder"
        case .artist: "music.mic"
        case .tag: "tag.fill"
        case .tagFilter: "line.3.horizontal.decrease.circle"
        }
    }

    var isCircle: Bool {
        if case .artist = self { return true }
        return false
    }

    /// Creation date, used by "Date imported" sorting.
    var createdAt: Date {
        switch self {
        case .playlist(let playlist, _, _): playlist.createdAt
        case .customAlbum(let album, _, _): album.createdAt
        case .folder(let folder, _): folder.createdAt
        case .tag(let tag, _): tag.createdAt
        default: .distantPast
        }
    }

    var lastPlayedAt: Date {
        if case .playlist(let playlist, _, _) = self { return playlist.lastPlayedAt ?? .distantPast }
        return .distantPast
    }
}

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all, local, playlists, albums, artists, tags

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .all: "All"
        case .playlists: "Playlists"
        case .albums: "Albums"
        case .local: "Local"
        case .artists: "Artists"
        case .tags: "Tags"
        }
    }
}
