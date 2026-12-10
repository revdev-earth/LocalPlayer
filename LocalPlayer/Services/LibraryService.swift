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

/// A physical folder the user imported songs from (only songs directly inside it).
nonisolated struct SourceFolderSummary: Identifiable, Hashable, Sendable {
    /// Path such as "Music/Bachata".
    let path: String
    let trackCount: Int
    let artwork: ArtworkSource
    var id: String { path }
    var name: String { path.split(separator: "/").last.map(String.init) ?? path }
    /// Folder that contains this one inside the import ("Music"), empty for a picked root.
    var parentPath: String { path.split(separator: "/").dropLast().joined(separator: "/") }
}

nonisolated struct LinkedFolderInfo: Identifiable, Sendable {
    let id: UUID
    let name: String
    let trackCount: Int
    let isAvailable: Bool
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
    private var sourceFolderIndex: [SourceFolderSummary] = []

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

    /// Removes songs: audio file (only when it was copied; linked files are never touched),
    /// covers, collection entries, tags and history.
    /// `rememberRemoval` keeps linked songs from coming back when their folder is synced again.
    func delete(_ list: [Track], rememberRemoval: Bool = true) {
        if rememberRemoval {
            let linked = Dictionary(grouping: list.filter { $0.linkedFolderID != nil }, by: { $0.linkedFolderID! })
            for folder in (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? [] {
                guard let tracks = linked[folder.id] else { continue }
                folder.excludedPaths += tracks.map(\.relativeFilePath)
            }
        }
        for track in list {
            let id = track.id
            onTrackDeleted(id)
            collections.deleteAll(forTrackID: id)
            tags.removeLinks(forTrackID: id)
            history.removeEntries(forTrackID: id)
            if !track.isLinked { storage.deleteFile(relativePath: track.relativeFilePath) }
            artwork.delete(path: track.originalArtworkPath)
            artwork.delete(path: track.customArtworkPath)
            context.delete(track)
        }
        save()
    }

    /// Removes every imported song and forgets every linked folder. Original files are never touched.
    /// Playlists, albums, folders and tags stay (empty).
    func removeAllImported() {
        delete(tracks.all(), rememberRemoval: false)
        for folder in (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? [] {
            context.delete(folder)
        }
        save()
    }

    // MARK: - Deleting files of linked folders

    /// Deletes the real files of linked songs from their folder (trash when the location has one) and removes
    /// the songs from the library. Songs that are not linked are ignored. Returns how many files were deleted.
    @discardableResult
    func deleteLinkedFiles(_ list: [Track]) -> Int {
        var removed: [Track] = []
        for track in list where track.isLinked {
            let url = track.fileURL
            var done = false
            var error: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &error) { target in
                if (try? FileManager.default.trashItem(at: target, resultingItemURL: nil)) != nil {
                    done = true
                } else {
                    done = (try? FileManager.default.removeItem(at: target)) != nil
                }
            }
            if done, error == nil { removed.append(track) }
        }
        // The files are gone, so there is nothing to keep out of future syncs.
        delete(removed, rememberRemoval: false)
        return removed.count
    }

    // MARK: - Moving files inside linked folders

    /// Sub-folders of `directory` (relative to the linked folder, "" for its root), empty ones included.
    func localDirectories(inLinkedFolder id: UUID, under directory: String) -> [String] {
        guard let root = LinkedFolderAccess.shared.rootURL(for: id) else { return [] }
        let base = directory.isEmpty ? root : root.appendingPathComponent(directory, isDirectory: true)
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: base, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )) ?? []
        return urls
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
            .map(\.lastPathComponent)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Creates a real folder inside a linked folder. Returns false if the name is invalid or taken.
    @discardableResult
    func createLocalDirectory(named name: String, under directory: String, inLinkedFolder id: UUID) -> Bool {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("/"), !clean.contains(":"), !clean.hasPrefix("."),
              let root = LinkedFolderAccess.shared.rootURL(for: id) else { return false }
        let base = directory.isEmpty ? root : root.appendingPathComponent(directory, isDirectory: true)
        let target = base.appendingPathComponent(clean, isDirectory: true)
        guard !FileManager.default.fileExists(atPath: target.path) else { return false }
        var done = false
        var error: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: [], error: &error) { url in
            done = (try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)) != nil
        }
        return done && error == nil
    }

    /// Same move, with the destination given as a source path such as "Music/Bachata" (as shown in Local).
    /// Fails when the folder belongs to a different linked folder than the song.
    @discardableResult
    func moveLinkedTrack(_ track: Track, toSourcePath path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        guard let rootName = parts.first, track.sourceFolder.split(separator: "/").first.map(String.init) == rootName else { return false }
        return moveLinkedTrack(track, toDirectory: parts.dropFirst().joined(separator: "/"))
    }

    /// Moves the real file of a linked song into another folder of the same linked folder.
    /// Other devices see it as moved by their sync; here the song keeps its tags, playlists and favorite.
    @discardableResult
    func moveLinkedTrack(_ track: Track, toDirectory directory: String) -> Bool {
        guard let id = track.linkedFolderID,
              let root = LinkedFolderAccess.shared.rootURL(for: id),
              let folder = (try? context.fetch(FetchDescriptor<LinkedFolder>()))?.first(where: { $0.id == id }) else { return false }
        let source = track.fileURL
        let fileName = source.lastPathComponent
        let base = directory.isEmpty ? root : root.appendingPathComponent(directory, isDirectory: true)
        let destination = base.appendingPathComponent(fileName)
        guard source.path != destination.path, !FileManager.default.fileExists(atPath: destination.path) else { return false }

        var moved = false
        var error: NSError?
        NSFileCoordinator().coordinate(writingItemAt: source, options: .forMoving,
                                       writingItemAt: destination, options: .forReplacing, error: &error) { from, to in
            moved = (try? FileManager.default.moveItem(at: from, to: to)) != nil
        }
        guard moved, error == nil else { return false }

        track.relativeFilePath = directory.isEmpty ? fileName : "\(directory)/\(fileName)"
        track.sourceFolder = directory.isEmpty ? folder.name : "\(folder.name)/\(directory)"
        track.folderPosition = 0
        save()
        return true
    }

    // MARK: - Linked folders

    func linkedFolders() -> [LinkedFolderInfo] {
        let folders = (try? context.fetch(FetchDescriptor<LinkedFolder>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let counts = Dictionary(grouping: tracks.all().compactMap(\.linkedFolderID), by: { $0 }).mapValues(\.count)
        return folders.map { folder in
            let root = LinkedFolderAccess.shared.rootURL(for: folder.id)
            return LinkedFolderInfo(id: folder.id, name: folder.name, trackCount: counts[folder.id] ?? 0,
                                    isAvailable: root.map { FileManager.default.fileExists(atPath: $0.path) } ?? false)
        }
    }

    /// One entry per linked folder (named like the folder), with every song inside it, subfolders included.
    func linkedRoots() -> [SourceFolderSummary] {
        rebuildIndexesIfNeeded()
        let folders = (try? context.fetch(FetchDescriptor<LinkedFolder>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return folders.map { folder in
            let inside = sourceFolderIndex.filter { $0.path == folder.name || $0.path.hasPrefix(folder.name + "/") }
            return SourceFolderSummary(path: folder.name, trackCount: inside.reduce(0) { $0 + $1.trackCount },
                                       artwork: inside.first?.artwork ?? .empty)
        }
    }

    /// Sub-folders one level below `path`, each counting the songs of everything under it.
    func localChildren(of path: String) -> [SourceFolderSummary] {
        rebuildIndexesIfNeeded()
        let prefix = path + "/"
        var grouped: [String: [SourceFolderSummary]] = [:]
        for summary in sourceFolderIndex where summary.path.hasPrefix(prefix) {
            guard let next = summary.path.dropFirst(prefix.count).split(separator: "/").first else { continue }
            grouped[prefix + next, default: []].append(summary)
        }
        return grouped.map { key, list in
            SourceFolderSummary(path: key, trackCount: list.reduce(0) { $0 + $1.trackCount }, artwork: list[0].artwork)
        }
        .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    func removeLinkedFolder(named name: String) {
        guard let match = linkedFolders().first(where: { $0.name == name }) else { return }
        removeLinkedFolder(id: match.id)
    }

    /// Stops linking a folder and removes its songs from the library. The files stay where they are.
    func removeLinkedFolder(id: UUID) {
        delete(tracks.all().filter { $0.linkedFolderID == id }, rememberRemoval: false)
        for folder in (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? [] where folder.id == id {
            context.delete(folder)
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

        let byFolder = Dictionary(grouping: all.filter { !$0.sourceFolder.isEmpty }, by: \.sourceFolder)
        sourceFolderIndex = byFolder.map { path, list in
            SourceFolderSummary(path: path, trackCount: list.count, artwork: ArtworkResolver.collage(of: list))
        }
        .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }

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

    /// Physical folders songs were imported from.
    func sourceFolders() -> [SourceFolderSummary] {
        rebuildIndexesIfNeeded()
        return sourceFolderIndex
    }

    func tracks(inSourceFolder path: String) -> [Track] {
        tracks.all().filter { $0.sourceFolder == path }
    }

    /// Songs of a source folder in the user's custom order: placed songs by position, then the rest A–Z.
    func orderedTracks(inSourceFolder path: String) -> [Track] {
        let list = tracks(inSourceFolder: path)
        let placed = list.filter { $0.folderPosition > 0 }.sorted { $0.folderPosition < $1.folderPosition }
        let rest = TrackSorter.sort(list.filter { $0.folderPosition == 0 }, by: .alphabetical)
        return placed + rest
    }

    /// Stores `ids` as the custom order of a source folder (1-based positions).
    func setFolderOrder(_ ids: [UUID]) {
        let byID = Dictionary(tracks.all().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, id) in ids.enumerated() {
            byID[id]?.folderPosition = index + 1
        }
        save()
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
