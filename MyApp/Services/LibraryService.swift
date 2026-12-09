import Foundation
import SwiftData
import UIKit

nonisolated struct ArtistSummary: Identifiable, Hashable, Sendable {
    let name: String
    let trackCount: Int
    let artwork: ArtworkSource
    var id: String { name }
}

nonisolated struct AlbumSummary: Identifiable, Hashable, Sendable {
    let name: String
    let artist: String
    let year: Int?
    let trackCount: Int
    let artwork: ArtworkSource
    var id: String { "\(name)|\(artist)" }
}

nonisolated struct GenreSummary: Identifiable, Hashable, Sendable {
    let name: String
    let trackCount: Int
    let artwork: ArtworkSource
    var id: String { name }
}

nonisolated struct LibraryCounts: Sendable {
    var tracks = 0
    var playlists = 0
    var albums = 0
}

/// Track-level library operations: metadata edits, covers, deletion and the
/// artist / album / genre indexes derived from metadata.
final class LibraryService {
    private let context: ModelContext
    private let tracks: TrackRepository
    private let collections: CollectionTrackRepository
    private let tags: TagService
    private let history: HistoryService
    private let artwork: ArtworkService
    private let imageCache: ImageCacheService
    private let storage: StorageService
    private let revision: LibraryRevision

    /// Lets the player drop deleted songs from the queue.
    var onTrackDeleted: @MainActor (UUID) -> Void = { _ in }

    private var indexRevision = -1
    private var artistIndex: [ArtistSummary] = []
    private var albumIndex: [AlbumSummary] = []
    private var genreIndex: [GenreSummary] = []

    init(context: ModelContext, tracks: TrackRepository, collections: CollectionTrackRepository,
         tags: TagService, history: HistoryService, artwork: ArtworkService,
         imageCache: ImageCacheService = .shared, storage: StorageService = .shared,
         revision: LibraryRevision) {
        self.context = context
        self.tracks = tracks
        self.collections = collections
        self.tags = tags
        self.history = history
        self.artwork = artwork
        self.imageCache = imageCache
        self.storage = storage
        self.revision = revision
    }

    // MARK: - Metadata and covers

    func updateMetadata(_ track: Track, to metadata: TrackMetadataSnapshot) {
        track.title = metadata.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if track.title.isEmpty { track.title = metadata.title }
        track.artist = metadata.artist.trimmingCharacters(in: .whitespacesAndNewlines)
        track.albumArtist = metadata.albumArtist.trimmingCharacters(in: .whitespacesAndNewlines)
        track.originalAlbum = metadata.album.trimmingCharacters(in: .whitespacesAndNewlines)
        track.genre = metadata.genre.trimmingCharacters(in: .whitespacesAndNewlines)
        track.year = metadata.year
        track.trackNumber = metadata.trackNumber
        track.discNumber = metadata.discNumber
        track.refreshSearchKey()
        save()
    }

    func restoreOriginalMetadata(_ track: Track) {
        track.restoreOriginalMetadata()
        save()
    }

    /// Sets (or clears, with nil) the custom cover of a song.
    func setCustomArtwork(_ track: Track, image: UIImage?) async {
        var newPath: String?
        if let image { newPath = await artwork.saveCustomImage(image) }
        if image != nil, newPath == nil { return }
        artwork.delete(path: track.customArtworkPath)
        track.customArtworkPath = newPath
        save()
    }

    // MARK: - Custom order

    /// Stores `ids` as the custom order of the library (1-based positions).
    func setCustomOrder(_ ids: [UUID]) {
        let byID = Dictionary(tracks.all().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, id) in ids.enumerated() {
            byID[id]?.libraryPosition = index + 1
        }
        save()
    }

    // MARK: - Deleting

    /// Permanently removes songs: audio file, covers, collection entries, tags and history.
    func delete(_ list: [Track]) {
        for track in list {
            let id = track.id
            onTrackDeleted(id)
            collections.deleteAll(forTrackID: id)
            tags.removeLinks(forTrackID: id)
            history.removeEntries(forTrackID: id)
            storage.deleteFile(relativePath: track.relativeFilePath)
            artwork.delete(path: track.originalArtworkPath)
            artwork.delete(path: track.customArtworkPath)
            context.delete(track)
        }
        save()
    }

    // MARK: - Counts

    func counts(playlists: Int, albums: Int) -> LibraryCounts {
        LibraryCounts(tracks: tracks.count(), playlists: playlists, albums: albums)
    }

    // MARK: - Indexes from metadata

    private func rebuildIndexesIfNeeded() {
        guard indexRevision != revision.value else { return }
        let all = tracks.all()

        let byArtist = Dictionary(grouping: all, by: \.groupingArtist)
        artistIndex = byArtist.map { name, list in
            ArtistSummary(name: name, trackCount: list.count, artwork: ArtworkResolver.collage(of: list))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        let withAlbum = all.filter { !$0.originalAlbum.isEmpty }
        let byAlbum = Dictionary(grouping: withAlbum) { "\($0.originalAlbum)|\($0.groupingArtist)" }
        albumIndex = byAlbum.values.map { list in
            let first = list[0]
            return AlbumSummary(
                name: first.originalAlbum, artist: first.groupingArtist,
                year: list.compactMap(\.year).min(), trackCount: list.count,
                artwork: ArtworkResolver.firstCover(of: list)
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        let byGenre = Dictionary(grouping: all.filter { !$0.genre.isEmpty }, by: \.genre)
        genreIndex = byGenre.map { name, list in
            GenreSummary(name: name, trackCount: list.count, artwork: ArtworkResolver.collage(of: list))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        indexRevision = revision.value
    }

    func artists() -> [ArtistSummary] {
        rebuildIndexesIfNeeded()
        return artistIndex
    }

    /// Albums detected from metadata (as opposed to custom albums).
    func originalAlbums() -> [AlbumSummary] {
        rebuildIndexesIfNeeded()
        return albumIndex
    }

    func genres() -> [GenreSummary] {
        rebuildIndexesIfNeeded()
        return genreIndex
    }

    func tracks(forArtist name: String) -> [Track] {
        tracks.all().filter { $0.groupingArtist == name }
    }

    /// Tracks of an original album in disc and track order.
    func tracks(forAlbum name: String, artist: String) -> [Track] {
        let list = tracks.all().filter { $0.originalAlbum == name && $0.groupingArtist == artist }
        return TrackSorter.sort(list, by: .album)
    }

    func tracks(forGenre name: String) -> [Track] {
        tracks.all().filter { $0.genre == name }
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
