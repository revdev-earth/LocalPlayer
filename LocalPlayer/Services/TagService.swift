import Foundation
import SwiftData

/// Custom tags, independent from the genre found in file metadata.
final class TagService {
    private let context: ModelContext
    private let tracks: TrackRepository
    private let revision: LibraryRevision

    init(context: ModelContext, tracks: TrackRepository, revision: LibraryRevision) {
        self.context = context
        self.tracks = tracks
        self.revision = revision
    }

    func all() -> [Tag] {
        let descriptor = FetchDescriptor<Tag>()
        let tags = (try? context.fetch(descriptor)) ?? []
        return tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func tag(id: UUID) -> Tag? {
        var descriptor = FetchDescriptor<Tag>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Creates a tag, or returns the existing one with the same name (ignoring case).
    @discardableResult
    func create(name: String, color: String) -> Tag? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let folded = TextNormalizer.fold(trimmed)
        if let existing = all().first(where: { TextNormalizer.fold($0.name) == folded }) { return existing }
        let tag = Tag(name: trimmed, color: color)
        context.insert(tag)
        save()
        return tag
    }

    func rename(_ tag: Tag, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        tag.name = trimmed
        save()
    }

    func setColor(_ tag: Tag, to color: String) {
        tag.color = color
        save()
    }

    func delete(_ tag: Tag) {
        let id = tag.id
        let links = (try? context.fetch(FetchDescriptor<TrackTag>(predicate: #Predicate { $0.tagID == id }))) ?? []
        for link in links { context.delete(link) }
        context.delete(tag)
        save()
    }

    // MARK: - Assignment

    func tagIDs(for trackID: UUID) -> Set<UUID> {
        let descriptor = FetchDescriptor<TrackTag>(predicate: #Predicate { $0.trackID == trackID })
        return Set(((try? context.fetch(descriptor)) ?? []).map(\.tagID))
    }

    func tags(for track: Track) -> [Tag] {
        let ids = tagIDs(for: track.id)
        return all().filter { ids.contains($0.id) }
    }

    /// Adds tags to several tracks at once.
    func assign(tagIDs: Set<UUID>, to trackIDs: [UUID]) {
        for trackID in trackIDs {
            let existing = self.tagIDs(for: trackID)
            for tagID in tagIDs where !existing.contains(tagID) {
                context.insert(TrackTag(trackID: trackID, tagID: tagID))
            }
        }
        save()
    }

    func remove(tagIDs: Set<UUID>, from trackIDs: [UUID]) {
        for trackID in trackIDs {
            let descriptor = FetchDescriptor<TrackTag>(predicate: #Predicate { $0.trackID == trackID })
            for link in (try? context.fetch(descriptor)) ?? [] where tagIDs.contains(link.tagID) {
                context.delete(link)
            }
        }
        save()
    }

    /// Makes the tags of one track exactly `tagIDs`.
    func setTags(_ newIDs: Set<UUID>, for trackID: UUID) {
        let descriptor = FetchDescriptor<TrackTag>(predicate: #Predicate { $0.trackID == trackID })
        let links = (try? context.fetch(descriptor)) ?? []
        var present = Set<UUID>()
        for link in links {
            if newIDs.contains(link.tagID) {
                present.insert(link.tagID)
            } else {
                context.delete(link)
            }
        }
        for tagID in newIDs.subtracting(present) {
            context.insert(TrackTag(trackID: trackID, tagID: tagID))
        }
        save()
    }

    func removeLinks(forTrackID trackID: UUID) {
        let descriptor = FetchDescriptor<TrackTag>(predicate: #Predicate { $0.trackID == trackID })
        for link in (try? context.fetch(descriptor)) ?? [] { context.delete(link) }
    }

    // MARK: - Queries

    /// Tracks that have all (`matchAll`) or any of the given tags.
    func tracks(withTagIDs tagIDs: Set<UUID>, matchAll: Bool) -> [Track] {
        guard !tagIDs.isEmpty else { return [] }
        let links = (try? context.fetch(FetchDescriptor<TrackTag>())) ?? []
        var tagsByTrack: [UUID: Set<UUID>] = [:]
        for link in links where tagIDs.contains(link.tagID) {
            tagsByTrack[link.trackID, default: []].insert(link.tagID)
        }
        let matching = tagsByTrack.filter { matchAll ? $0.value.count == tagIDs.count : !$0.value.isEmpty }
        return tracks.tracks(ids: Array(matching.keys))
    }

    /// Number of tracks per tag.
    func trackCounts() -> [UUID: Int] {
        let links = (try? context.fetch(FetchDescriptor<TrackTag>())) ?? []
        var counts: [UUID: Int] = [:]
        for link in links { counts[link.tagID, default: 0] += 1 }
        return counts
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
