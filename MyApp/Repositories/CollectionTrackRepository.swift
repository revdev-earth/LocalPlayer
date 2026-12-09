import Foundation
import SwiftData
import SwiftUI // IndexSet-based Array.move

/// Ordered track membership of playlists and custom albums.
/// Positions are explicit and always rewritten as 0...n-1 so the manual order is stable.
final class CollectionTrackRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func entries(collectionID: UUID) -> [CollectionTrack] {
        let descriptor = FetchDescriptor<CollectionTrack>(
            predicate: #Predicate { $0.collectionID == collectionID },
            sortBy: [SortDescriptor(\.position)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func trackIDs(collectionID: UUID) -> [UUID] {
        entries(collectionID: collectionID).map(\.trackID)
    }

    func count(collectionID: UUID) -> Int {
        let descriptor = FetchDescriptor<CollectionTrack>(predicate: #Predicate { $0.collectionID == collectionID })
        return (try? context.fetchCount(descriptor)) ?? 0
    }

    /// Appends tracks that are not already in the collection. Returns how many were added.
    @discardableResult
    func add(trackIDs: [UUID], to collectionID: UUID, kind: CollectionKind) -> Int {
        let current = entries(collectionID: collectionID)
        var existing = Set(current.map(\.trackID))
        var position = (current.last?.position ?? -1) + 1
        var added = 0
        for id in trackIDs where !existing.contains(id) {
            context.insert(CollectionTrack(collectionID: collectionID, collectionType: kind, trackID: id, position: position))
            existing.insert(id)
            position += 1
            added += 1
        }
        return added
    }

    func remove(trackIDs: Set<UUID>, from collectionID: UUID) {
        var remaining: [CollectionTrack] = []
        for entry in entries(collectionID: collectionID) {
            if trackIDs.contains(entry.trackID) {
                context.delete(entry)
            } else {
                remaining.append(entry)
            }
        }
        reindex(remaining)
    }

    func move(collectionID: UUID, from source: IndexSet, to destination: Int) {
        var list = entries(collectionID: collectionID)
        list.move(fromOffsets: source, toOffset: destination)
        reindex(list)
    }

    func deleteAll(collectionID: UUID) {
        for entry in entries(collectionID: collectionID) {
            context.delete(entry)
        }
    }

    /// Removes a track from every collection (used when the track is deleted from the library).
    func deleteAll(forTrackID trackID: UUID) {
        let descriptor = FetchDescriptor<CollectionTrack>(predicate: #Predicate { $0.trackID == trackID })
        let affected = (try? context.fetch(descriptor)) ?? []
        let collections = Set(affected.map(\.collectionID))
        for entry in affected { context.delete(entry) }
        for collectionID in collections {
            reindex(entries(collectionID: collectionID).filter { $0.trackID != trackID })
        }
    }

    /// IDs of the collections of `kind` that contain `trackID`.
    func collectionIDs(containing trackID: UUID, kind: CollectionKind) -> Set<UUID> {
        let raw = kind.rawValue
        let descriptor = FetchDescriptor<CollectionTrack>(
            predicate: #Predicate { $0.trackID == trackID && $0.collectionTypeRaw == raw }
        )
        return Set(((try? context.fetch(descriptor)) ?? []).map(\.collectionID))
    }

    private func reindex(_ entries: [CollectionTrack]) {
        for (position, entry) in entries.enumerated() where entry.position != position {
            entry.position = position
        }
    }
}
