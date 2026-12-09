import Foundation
import SwiftData

/// Local listening history entry.
@Model
final class ListeningHistory {
    @Attribute(.unique) var id: UUID
    var trackID: UUID
    var playedAt: Date
    var listenedDuration: Double

    init(trackID: UUID, playedAt: Date = .now, listenedDuration: Double) {
        self.id = UUID()
        self.trackID = trackID
        self.playedAt = playedAt
        self.listenedDuration = listenedDuration
    }
}
