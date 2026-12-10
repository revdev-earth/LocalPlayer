import Foundation
import SwiftData

/// Local listening history. Nothing leaves the device.
final class HistoryService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func record(trackID: UUID, listenedDuration: Double) {
        context.insert(ListeningHistory(trackID: trackID, listenedDuration: listenedDuration))
    }

    /// Tracks ordered by most recent playback.
    func recentlyPlayedTracks(limit: Int) -> [Track] {
        var descriptor = FetchDescriptor<Track>(
            predicate: #Predicate { $0.lastPlayedAt != nil },
            sortBy: [SortDescriptor(\.lastPlayedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    func removeEntries(forTrackID trackID: UUID) {
        let descriptor = FetchDescriptor<ListeningHistory>(predicate: #Predicate { $0.trackID == trackID })
        for entry in (try? context.fetch(descriptor)) ?? [] {
            context.delete(entry)
        }
    }

    func clearHistory() {
        for entry in (try? context.fetch(FetchDescriptor<ListeningHistory>())) ?? [] {
            context.delete(entry)
        }
        for track in (try? context.fetch(FetchDescriptor<Track>(predicate: #Predicate { $0.lastPlayedAt != nil }))) ?? [] {
            track.lastPlayedAt = nil
        }
        try? context.save()
    }
}
