import Foundation

/// Kind of ordered collection stored in `CollectionTrack`.
nonisolated enum CollectionKind: String, Codable, Sendable {
    case playlist
    case album
}

/// Kind of item stored in `FolderItem`. Sub-folders are not items: they point to
/// their parent through `Folder.parentFolderID`, which is the single source of truth.
nonisolated enum FolderItemType: String, Codable, Sendable {
    case playlist
    case album
}

nonisolated enum RepeatMode: String, Codable, Sendable, CaseIterable {
    case off
    case all
    case one

    var next: RepeatMode {
        switch self {
        case .off: .all
        case .all: .one
        case .one: .off
        }
    }
}

nonisolated enum TrackSortOption: String, CaseIterable, Identifiable, Sendable {
    case alphabetical
    case dateAdded
    case recentlyPlayed
    case artist
    case album
    case duration
    case manual

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .alphabetical: "Alphabetical"
        case .dateAdded: "Date imported"
        case .recentlyPlayed: "Recently played"
        case .artist: "Artist"
        case .album: "Album"
        case .duration: "Duration"
        case .manual: "Manual order"
        }
    }

    var systemImage: String {
        switch self {
        case .alphabetical: "textformat"
        case .dateAdded: "calendar"
        case .recentlyPlayed: "clock"
        case .artist: "music.mic"
        case .album: "square.stack"
        case .duration: "timer"
        case .manual: "line.3.horizontal"
        }
    }
}

nonisolated enum LibraryViewMode: String, CaseIterable, Sendable {
    case list
    case grid
}

/// Original metadata captured at import time so edits can be reverted.
nonisolated struct TrackMetadataSnapshot: Codable, Hashable, Sendable {
    var title: String
    var artist: String
    var albumArtist: String
    var album: String
    var genre: String
    var year: Int?
    var trackNumber: Int?
    var discNumber: Int?
}
