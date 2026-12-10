import Foundation
import SwiftData

/// Access to tracks. The full list and an id index are cached per library revision,
/// so repeated lookups (queues, collections, search) do not hit the database again.
final class TrackRepository {
    private let context: ModelContext
    private let revision: LibraryRevision
    private var cachedRevision = -1
    private var cachedAll: [Track] = []
    private var cachedByID: [UUID: Track] = [:]

    init(context: ModelContext, revision: LibraryRevision) {
        self.context = context
        self.revision = revision
    }

    private func refreshIfNeeded() {
        guard cachedRevision != revision.value else { return }
        let descriptor = FetchDescriptor<Track>(sortBy: [SortDescriptor(\.dateAdded, order: .reverse)])
        cachedAll = (try? context.fetch(descriptor)) ?? []
        cachedByID = Dictionary(cachedAll.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        cachedRevision = revision.value
    }

    /// Every track, newest import first.
    func all() -> [Track] {
        refreshIfNeeded()
        return cachedAll
    }

    func track(id: UUID) -> Track? {
        refreshIfNeeded()
        return cachedByID[id]
    }

    /// Tracks for `ids`, keeping the order of `ids` and skipping unknown ones.
    func tracks(ids: [UUID]) -> [Track] {
        refreshIfNeeded()
        return ids.compactMap { cachedByID[$0] }
    }

    func count() -> Int {
        (try? context.fetchCount(FetchDescriptor<Track>())) ?? 0
    }

    func recentlyAdded(limit: Int) -> [Track] {
        Array(all().prefix(limit))
    }

    /// Favorites in manual order.
    func favorites() -> [Track] {
        all().filter(\.isFavorite).sorted { $0.favoritePosition < $1.favoritePosition }
    }
}

/// Sorting shared by every track list.
enum TrackSorter {
    /// The user's custom order of the whole library; songs never placed (position 0) go first, newest first.
    static func libraryOrder(_ tracks: [Track]) -> [Track] {
        tracks.sorted { lhs, rhs in
            if lhs.libraryPosition != rhs.libraryPosition { return lhs.libraryPosition < rhs.libraryPosition }
            return lhs.dateAdded > rhs.dateAdded
        }
    }

    static func sort(_ tracks: [Track], by option: TrackSortOption) -> [Track] {
        let titleOrder: (Track, Track) -> Bool = { lhs, rhs in
            lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
        // Album, then disc, then track number, then title.
        let albumOrder: (Track, Track) -> Bool = { lhs, rhs in
            let album = lhs.originalAlbum.localizedStandardCompare(rhs.originalAlbum)
            if album != .orderedSame { return album == .orderedAscending }
            let discs = (lhs.discNumber ?? 0, rhs.discNumber ?? 0)
            if discs.0 != discs.1 { return discs.0 < discs.1 }
            let numbers = (lhs.trackNumber ?? 0, rhs.trackNumber ?? 0)
            if numbers.0 != numbers.1 { return numbers.0 < numbers.1 }
            return titleOrder(lhs, rhs)
        }

        switch option {
        case .manual:
            return tracks
        case .alphabetical:
            return tracks.sorted(by: titleOrder)
        case .dateAdded:
            return tracks.sorted { $0.dateAdded > $1.dateAdded }
        case .recentlyPlayed:
            return tracks.sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
        case .artist:
            return tracks.sorted { lhs, rhs in
                let artist = lhs.artist.localizedStandardCompare(rhs.artist)
                if artist != .orderedSame { return artist == .orderedAscending }
                return albumOrder(lhs, rhs)
            }
        case .album:
            return tracks.sorted(by: albumOrder)
        case .duration:
            return tracks.sorted { $0.duration < $1.duration }
        }
    }
}
