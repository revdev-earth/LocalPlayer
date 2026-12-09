import Foundation
import SwiftData

/// A song imported into the library. The audio file lives once in private storage;
/// playlists, albums and tags only reference it by `id`.
@Model
final class Track {
    @Attribute(.unique) var id: UUID
    var title: String
    var artist: String
    var albumArtist: String
    var originalAlbum: String
    var genre: String
    var year: Int?
    var trackNumber: Int?
    var discNumber: Int?
    var duration: Double
    /// Path relative to the library base directory (the container path can change between launches),
    /// or relative to the linked folder when `linkedFolderID` is set.
    var relativeFilePath: String
    var fileHash: String
    var fileFormat: String
    var fileSize: Int64
    var sampleRate: Double?
    var bitrate: Double?
    var originalArtworkPath: String?
    var customArtworkPath: String?
    /// JSON-encoded `TrackMetadataSnapshot` taken at import time.
    var originalMetadata: Data?
    var dateAdded: Date
    var lastPlayedAt: Date?
    var playCount: Int
    var isFavorite: Bool
    var favoritePosition: Int
    /// Position in the user's custom order of "All songs" (1-based). 0 means "never placed":
    /// those songs (new imports) come first. The default value keeps the store migratable.
    var libraryPosition: Int = 0
    /// Physical folder the song was imported from, relative to the picked folder's parent
    /// (e.g. "Music/Bachata"). Empty for songs picked one by one. The default keeps the store migratable.
    var sourceFolder: String = ""
    /// Set when the audio is played from a linked folder instead of a copy in private storage.
    var linkedFolderID: UUID?
    /// Position in the custom order of its source folder (1-based). 0 means "never placed":
    /// those songs follow the placed ones, alphabetically. The default keeps the store migratable.
    var folderPosition: Int = 0
    /// Case/diacritic-folded text used by search.
    var searchKey: String

    init(
        id: UUID = UUID(),
        title: String,
        artist: String = "",
        albumArtist: String = "",
        originalAlbum: String = "",
        genre: String = "",
        year: Int? = nil,
        trackNumber: Int? = nil,
        discNumber: Int? = nil,
        duration: Double = 0,
        relativeFilePath: String,
        fileHash: String,
        fileFormat: String,
        fileSize: Int64 = 0,
        sampleRate: Double? = nil,
        bitrate: Double? = nil,
        originalArtworkPath: String? = nil,
        customArtworkPath: String? = nil,
        originalMetadata: Data? = nil,
        dateAdded: Date = .now
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.albumArtist = albumArtist
        self.originalAlbum = originalAlbum
        self.genre = genre
        self.year = year
        self.trackNumber = trackNumber
        self.discNumber = discNumber
        self.duration = duration
        self.relativeFilePath = relativeFilePath
        self.fileHash = fileHash
        self.fileFormat = fileFormat
        self.fileSize = fileSize
        self.sampleRate = sampleRate
        self.bitrate = bitrate
        self.originalArtworkPath = originalArtworkPath
        self.customArtworkPath = customArtworkPath
        self.originalMetadata = originalMetadata
        self.dateAdded = dateAdded
        self.lastPlayedAt = nil
        self.playCount = 0
        self.isFavorite = false
        self.favoritePosition = 0
        self.searchKey = ""
        refreshSearchKey()
    }

    // MARK: - Derived values

    var isLinked: Bool { linkedFolderID != nil }

    var fileURL: URL {
        if let linkedFolderID {
            // An unavailable folder gives a path that does not exist, so the file counts as missing.
            return LinkedFolderAccess.shared.url(for: linkedFolderID, relativePath: relativeFilePath)
                ?? StorageService.shared.url(forRelativePath: "Unavailable/\(relativeFilePath)")
        }
        return StorageService.shared.url(forRelativePath: relativeFilePath)
    }

    var artworkSource: ArtworkSource {
        ArtworkSource(customPath: customArtworkPath, originalPath: originalArtworkPath)
    }

    /// Artist used for grouping: album artist when present, otherwise the track artist.
    var groupingArtist: String { albumArtist.isEmpty ? artist : albumArtist }

    var snapshot: TrackMetadataSnapshot? {
        guard let originalMetadata else { return nil }
        return try? JSONDecoder().decode(TrackMetadataSnapshot.self, from: originalMetadata)
    }

    var currentMetadata: TrackMetadataSnapshot {
        TrackMetadataSnapshot(
            title: title, artist: artist, albumArtist: albumArtist, album: originalAlbum,
            genre: genre, year: year, trackNumber: trackNumber, discNumber: discNumber
        )
    }

    var hasEditedMetadata: Bool {
        guard let snapshot else { return false }
        return snapshot != currentMetadata
    }

    func refreshSearchKey() {
        searchKey = TextNormalizer.fold([title, artist, albumArtist, originalAlbum, genre].joined(separator: " "))
    }

    /// Reverts editable metadata to what the file contained at import time.
    func restoreOriginalMetadata() {
        guard let snapshot else { return }
        title = snapshot.title
        artist = snapshot.artist
        albumArtist = snapshot.albumArtist
        originalAlbum = snapshot.album
        genre = snapshot.genre
        year = snapshot.year
        trackNumber = snapshot.trackNumber
        discNumber = snapshot.discNumber
        refreshSearchKey()
    }
}
