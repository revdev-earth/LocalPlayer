import Foundation
import SwiftData

/// Custom albums, independent from the albums found in file metadata.
final class AlbumService {
    private let context: ModelContext
    private let collections: CollectionTrackRepository
    private let tracks: TrackRepository
    private let artwork: ArtworkService
    private let revision: LibraryRevision
    /// Removes folder references when an album is deleted.
    var onWillDelete: (UUID) -> Void = { _ in }

    init(context: ModelContext, collections: CollectionTrackRepository, tracks: TrackRepository,
         artwork: ArtworkService, revision: LibraryRevision) {
        self.context = context
        self.collections = collections
        self.tracks = tracks
        self.artwork = artwork
        self.revision = revision
    }

    func all() -> [Album] {
        (try? context.fetch(FetchDescriptor<Album>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
    }

    func album(id: UUID) -> Album? {
        var descriptor = FetchDescriptor<Album>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func count() -> Int {
        (try? context.fetchCount(FetchDescriptor<Album>())) ?? 0
    }

    @discardableResult
    func create(name: String, descriptionText: String = "", trackIDs: [UUID] = []) -> Album {
        let album = Album(name: name.trimmingCharacters(in: .whitespacesAndNewlines), descriptionText: descriptionText)
        context.insert(album)
        collections.add(trackIDs: trackIDs, to: album.id, kind: .album)
        save()
        return album
    }

    func update(_ album: Album, name: String, descriptionText: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { album.name = trimmed }
        album.descriptionText = descriptionText
        album.updatedAt = .now
        save()
    }

    func setArtwork(_ album: Album, path: String?) {
        artwork.delete(path: album.artworkPath)
        album.artworkPath = path
        album.updatedAt = .now
        save()
    }

    /// Deleting an album never deletes music files.
    func delete(_ album: Album) {
        onWillDelete(album.id)
        collections.deleteAll(collectionID: album.id)
        artwork.delete(path: album.artworkPath)
        context.delete(album)
        save()
    }

    // MARK: - Tracks

    func tracks(in album: Album) -> [Track] {
        tracks.tracks(ids: collections.trackIDs(collectionID: album.id))
    }

    func trackCount(in album: Album) -> Int {
        collections.count(collectionID: album.id)
    }

    @discardableResult
    func add(trackIDs: [UUID], to album: Album) -> Int {
        let added = collections.add(trackIDs: trackIDs, to: album.id, kind: .album)
        album.updatedAt = .now
        save()
        return added
    }

    func remove(trackIDs: Set<UUID>, from album: Album) {
        collections.remove(trackIDs: trackIDs, from: album.id)
        album.updatedAt = .now
        save()
    }

    func move(in album: Album, from source: IndexSet, to destination: Int) {
        collections.move(collectionID: album.id, from: source, to: destination)
        album.updatedAt = .now
        save()
    }

    func albumIDs(containing trackID: UUID) -> Set<UUID> {
        collections.collectionIDs(containing: trackID, kind: .album)
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
