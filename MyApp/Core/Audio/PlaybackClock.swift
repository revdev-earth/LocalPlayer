import Observation

/// Playback time lives in its own observable object so the 2 Hz time updates
/// only invalidate the views that show progress, not everything observing the player.
@Observable
final class PlaybackClock {
    var currentTime: Double = 0
    var duration: Double = 0

    var progress: Double {
        duration > 0 ? min(max(currentTime / duration, 0), 1) : 0
    }
}
