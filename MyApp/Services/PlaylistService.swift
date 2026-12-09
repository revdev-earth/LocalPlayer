import Foundation
import SwiftData

/// Fully custom playlists. Tracks are referenced, never copied.
final class PlaylistService {
    private let context: ModelContext
    private let collections: CollectionTrackRepository
    private let tracks: TrackRepository
    private let artwork: ArtworkService
    private let revision: LibraryRevision
    /// Removes folder references when a playlist is deleted.
    var onWillDelete: (UUID) -> Void = { _ in }

    init(context: ModelContext, collections: CollectionTrackRepository, tracks: TrackRepository,
         artwork: ArtworkService, revision: LibraryRevision) {
        self.context = context
        self.collections = collections
        self.tracks = tracks
        self.artwork = artwork
        self.revision = revision
    }

    func all() -> [Playlist] {
        (try? context.fetch(FetchDescriptor<Playlist>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
    }

    func playlist(id: UUID) -> Playlist? {
        var descriptor = FetchDescriptor<Playlist>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func recentlyPlayed(limit: Int) -> [Playlist] {
        var descriptor = FetchDescriptor<Playlist>(
            predicate: #Predicate { $0.lastPlayedAt != nil },
            sortBy: [SortDescriptor(\.lastPlayedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    func count() -> Int {
        (try? context.fetchCount(FetchDescriptor<Playlist>())) ?? 0
    }

    @discardableResult
    func create(name: String, descriptionText: String = "", trackIDs: [UUID] = []) -> Playlist {
        let playlist = Playlist(name: name.trimmingCharacters(in: .whitespacesAndNewlines), descriptionText: descriptionText)
        context.insert(playlist)
        collections.add(trackIDs: trackIDs, to: playlist.id, kind: .playlist)
        save()
        return playlist
    }

    func update(_ playlist: Playlist, name: String, descriptionText: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { playlist.name = trimmed }
        playlist.descriptionText = descriptionText
        playlist.updatedAt = .now
        save()
    }

    func setArtwork(_ playlist: Playlist, path: String?) {
        artwork.delete(path: playlist.artworkPath)
        playlist.artworkPath = path
        playlist.updatedAt = .now
        save()
    }

    /// Copies the playlist structure. Audio files are shared, not duplicated.
    @discardableResult
    func duplicate(_ playlist: Playlist) -> Playlist {
        let copy = create(
            name: L10n.format("%@ (copy)", playlist.name),
            descriptionText: playlist.descriptionText,
            trackIDs: collections.trackIDs(collectionID: playlist.id)
        )
        return copy
    }

    func delete(_ playlist: Playlist) {
        onWillDelete(playlist.id)
        collections.deleteAll(collectionID: playlist.id)
        artwork.delete(path: playlist.artworkPath)
        context.delete(playlist)
        save()
    }

    // MARK: - Tracks

    func tracks(in playlist: Playlist) -> [Track] {
        tracks.tracks(ids: collections.trackIDs(collectionID: playlist.id))
    }

    func trackCount(in playlist: Playlist) -> Int {
        collections.count(collectionID: playlist.id)
    }

    @discardableResult
    func add(trackIDs: [UUID], to playlist: Playlist) -> Int {
        let added = collections.add(trackIDs: trackIDs, to: playlist.id, kind: .playlist)
        playlist.updatedAt = .now
        save()
        return added
    }

    func remove(trackIDs: Set<UUID>, from playlist: Playlist) {
        collections.remove(trackIDs: trackIDs, from: playlist.id)
        playlist.updatedAt = .now
        save()
    }

    func move(in playlist: Playlist, from source: IndexSet, to destination: Int) {
        collections.move(collectionID: playlist.id, from: source, to: destination)
        playlist.updatedAt = .now
        save()
    }

    func playlistIDs(containing trackID: UUID) -> Set<UUID> {
        collections.collectionIDs(containing: trackID, kind: .playlist)
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
