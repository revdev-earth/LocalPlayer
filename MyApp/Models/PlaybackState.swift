import Foundation
import SwiftData

/// Persistent player state (a single row). Restored on launch without autoplay.
@Model
final class PlaybackState {
    var currentTrackID: UUID?
    var currentPosition: Double
    /// Actual play order (already shuffled when shuffle is on).
    var queueTrackIDs: [UUID]
    /// Order before shuffling, used to restore it when shuffle is turned off.
    var originalOrderTrackIDs: [UUID]
    var currentQueueIndex: Int
    var shuffleEnabled: Bool
    var repeatModeRaw: String
    var sourceCollectionID: UUID?
    /// Display name of the playback context (playlist, album, ...).
    var sourceName: String

    var repeatMode: RepeatMode {
        get { RepeatMode(rawValue: repeatModeRaw) ?? .off }
        set { repeatModeRaw = newValue.rawValue }
    }

    init() {
        self.currentTrackID = nil
        self.currentPosition = 0
        self.queueTrackIDs = []
        self.originalOrderTrackIDs = []
        self.currentQueueIndex = 0
        self.shuffleEnabled = false
        self.repeatModeRaw = RepeatMode.off.rawValue
        self.sourceCollectionID = nil
        self.sourceName = ""
    }
}
