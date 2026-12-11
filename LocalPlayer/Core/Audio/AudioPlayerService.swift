import AVFoundation
import Observation
import SwiftData

/// Where the current queue came from (shown as "Playing from …" in the player).
struct PlaybackSource: Equatable {
    var name: String
    var collectionID: UUID?

    static let none = PlaybackSource(name: "", collectionID: nil)
}

/// The single playback engine shared by the whole app. Screens never create their own player.
@Observable
final class AudioPlayerService {
    // MARK: - Observable state

    private(set) var currentTrack: Track?
    private(set) var isPlaying = false
    private(set) var queue = PlaybackQueueService()
    private(set) var source = PlaybackSource.none
    /// Time and duration, kept apart so frequent updates stay cheap.
    @ObservationIgnored let clock = PlaybackClock()

    var shuffleEnabled: Bool { queue.isShuffled }
    var repeatMode: RepeatMode { queue.repeatMode }
    var hasCurrentTrack: Bool { currentTrack != nil }

    /// Songs after the current one, in play order.
    var upNextTracks: [Track] {
        queue.upNextIDs.compactMap { track(for: $0) }
    }

    // MARK: - Dependencies

    let equalizer = Equalizer()
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let audioSession: AudioSessionService
    @ObservationIgnored private let nowPlaying: NowPlayingService
    @ObservationIgnored private let history: HistoryService
    @ObservationIgnored private let storage = StorageService.shared

    @ObservationIgnored private var trackCache: [UUID: Track] = [:]
    @ObservationIgnored private var endTask: Task<Void, Never>?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var wasPlayingBeforeInterruption = false
    @ObservationIgnored private var listenedSeconds = 0.0
    @ObservationIgnored private var lastTickTime = 0.0
    @ObservationIgnored private var lastPersistedPosition = 0.0
    @ObservationIgnored private var sessionTrack: Track?
    @ObservationIgnored private var cachedState: PlaybackState?

    /// Called after play counts or history changed so lists can refresh.
    @ObservationIgnored var onLibraryChanged: @MainActor () -> Void = {}

    init(context: ModelContext, history: HistoryService) {
        self.context = context
        self.history = history
        self.audioSession = AudioSessionService()
        self.nowPlaying = NowPlayingService()

        audioSession.configure()
        audioSession.onInterruptionBegan = { [weak self] in self?.handleInterruptionBegan() }
        audioSession.onInterruptionEnded = { [weak self] shouldResume in self?.handleInterruptionEnded(shouldResume) }
        audioSession.onOutputDisconnected = { [weak self] in self?.pause() }

        installTimeObserver(interval: Self.foregroundTickInterval)
    }

    /// Seconds between time updates while the screen is visible / while the app is in the background.
    private static let foregroundTickInterval = 0.5
    private static let backgroundTickInterval = 1.0
    /// Seconds of playback between saves of the position.
    private static let positionSaveInterval = 30.0

    /// Updates less often when nothing on screen shows the time, so the CPU wakes up half as much.
    func setBackground(_ isBackground: Bool) {
        installTimeObserver(interval: isBackground ? Self.backgroundTickInterval : Self.foregroundTickInterval)
    }

    private func installTimeObserver(interval: Double) {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: interval, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time.seconds) }
        }
    }

    // MARK: - Starting playback

    /// Replaces the queue with `tracks` and starts playing.
    func play(tracks: [Track], startIndex: Int = 0, shuffle: Bool = false, source: PlaybackSource) {
        guard !tracks.isEmpty else { return }
        for track in tracks { trackCache[track.id] = track }
        queue.load(ids: tracks.map(\.id), startIndex: startIndex, shuffle: shuffle)
        self.source = source
        markSourcePlayed()
        loadCurrent(autoplay: true)
    }

    /// Plays `track` as part of `tracks` (used when tapping a row).
    func play(track: Track, in tracks: [Track], source: PlaybackSource) {
        let index = tracks.firstIndex { $0.id == track.id } ?? 0
        play(tracks: tracks, startIndex: index, shuffle: shuffleEnabled, source: source)
    }

    // MARK: - Transport

    func play() {
        guard currentTrack != nil else { return }
        audioSession.activate()
        player.play()
        isPlaying = true
        nowPlaying.updateProgress(elapsed: clock.currentTime, isPlaying: true)
    }

    func pause() {
        player.pause()
        isPlaying = false
        nowPlaying.updateProgress(elapsed: clock.currentTime, isPlaying: false)
        persistPosition()
    }

    /// Publishes the current song to the lock screen again (called when the app leaves the foreground).
    func refreshNowPlaying() {
        guard let track = currentTrack else { return }
        nowPlaying.update(track: track, elapsed: clock.currentTime, duration: track.duration, isPlaying: isPlaying)
    }

    func togglePlayPause() {
        isPlaying ? pause() : play()
    }

    func next() {
        guard !queue.isEmpty else { return }
        if queue.advance(automatic: false) {
            loadCurrent(autoplay: true)
        }
    }

    func previous() {
        guard !queue.isEmpty else { return }
        // Within the first seconds go to the previous song, otherwise restart the current one.
        if clock.currentTime > 3 || !queue.goBack() {
            seek(to: 0)
            return
        }
        loadCurrent(autoplay: true)
    }

    /// Goes to the previous song even when the current one has been playing for a while
    /// (swipes change the song; the "previous" button restarts it first). Restarts it if there is none.
    func skipToPreviousTrack() {
        guard !queue.isEmpty else { return }
        if queue.goBack() {
            loadCurrent(autoplay: true)
        } else {
            seek(to: 0)
        }
    }

    func seek(to seconds: Double) {
        let target = max(0, min(seconds, clock.duration > 0 ? clock.duration : seconds))
        clock.currentTime = target
        lastTickTime = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        nowPlaying.updateProgress(elapsed: target, isPlaying: isPlaying)
    }

    func seek(toFraction fraction: Double) {
        seek(to: clock.duration * min(max(fraction, 0), 1))
    }

    func skip(by seconds: Double) {
        seek(to: clock.currentTime + seconds)
    }

    func toggleShuffle() {
        queue.setShuffle(!queue.isShuffled)
        persistState()
    }

    func cycleRepeatMode() {
        queue.repeatMode = queue.repeatMode.next
        persistState()
    }

    // MARK: - Queue editing

    func playNext(_ track: Track) {
        trackCache[track.id] = track
        let wasEmpty = queue.isEmpty
        queue.playNext(track.id)
        if wasEmpty { source = PlaybackSource(name: "", collectionID: nil); loadCurrent(autoplay: true) } else { persistState() }
    }

    func addToQueue(_ track: Track) {
        trackCache[track.id] = track
        let wasEmpty = queue.isEmpty
        queue.append(track.id)
        if wasEmpty { source = PlaybackSource(name: "", collectionID: nil); loadCurrent(autoplay: true) } else { persistState() }
    }

    func playNext(_ tracks: [Track]) {
        for track in tracks.reversed() { playNext(track) }
    }

    func addToQueue(_ tracks: [Track]) {
        for track in tracks { addToQueue(track) }
    }

    func removeUpNext(at offsets: IndexSet) {
        for offset in offsets.sorted(by: >) { queue.removeUpNext(at: offset) }
        persistState()
    }

    func clearUpNext() {
        queue.clearUpNext()
        persistState()
    }

    func moveUpNext(from source: IndexSet, to destination: Int) {
        queue.moveUpNext(from: source, to: destination)
        persistState()
    }

    /// Jumps to an upcoming song. `offset` is relative to `upNextTracks`.
    func playUpNext(at offset: Int) {
        queue.playUpNext(at: offset)
        loadCurrent(autoplay: true)
    }

    /// Removes a deleted song from the queue and stops it if it was playing.
    func trackWasDeleted(_ id: UUID) {
        let wasCurrent = queue.remove(trackID: id)
        trackCache[id] = nil
        if sessionTrack?.id == id { sessionTrack = nil; listenedSeconds = 0 }
        if wasCurrent {
            if queue.isEmpty { stopAndClear() } else { loadCurrent(autoplay: isPlaying) }
        } else {
            persistState()
        }
    }

    // MARK: - Loading

    private func loadCurrent(autoplay: Bool, startAt: Double = 0) {
        guard let id = queue.currentID else { stopAndClear(); return }

        guard let track = track(for: id), FileManager.default.fileExists(atPath: track.fileURL.path) else {
            // The song or its file is gone: drop it from the queue and move on.
            _ = queue.remove(trackID: id)
            trackCache[id] = nil
            if queue.isEmpty { stopAndClear() } else { loadCurrent(autoplay: autoplay) }
            return
        }

        finishListeningSession()

        currentTrack = track
        sessionTrack = track
        listenedSeconds = 0
        lastTickTime = startAt
        lastPersistedPosition = startAt

        let item = AVPlayerItem(url: track.fileURL)
        observeEnd(of: item)
        equalizer.attach(to: item)
        player.replaceCurrentItem(with: item)
        if startAt > 0 {
            player.seek(to: CMTime(seconds: startAt, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        clock.currentTime = startAt
        clock.duration = track.duration

        if autoplay {
            audioSession.activate()
            player.play()
            isPlaying = true
            track.lastPlayedAt = .now
        } else {
            player.pause()
            isPlaying = false
        }

        nowPlaying.update(track: track, elapsed: startAt, duration: track.duration, isPlaying: isPlaying)
        persistState()
    }

    private func stopAndClear() {
        finishListeningSession()
        endTask?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentTrack = nil
        sessionTrack = nil
        isPlaying = false
        source = .none
        queue.clear()
        clock.currentTime = 0
        clock.duration = 0
        nowPlaying.update(track: nil, elapsed: 0, duration: 0, isPlaying: false)
        persistState()
    }

    private func observeEnd(of item: AVPlayerItem) {
        endTask?.cancel()
        endTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .AVPlayerItemDidPlayToEndTime, object: item) {
                self?.handleItemEnded()
                break
            }
        }
    }

    private func handleItemEnded() {
        finishListeningSession()
        if queue.advance(automatic: true) {
            loadCurrent(autoplay: true)
        } else {
            // End of the queue: stay on the last song, paused at the start.
            isPlaying = false
            seek(to: 0)
            player.pause()
            nowPlaying.updateProgress(elapsed: 0, isPlaying: false)
            persistPosition()
        }
    }

    // MARK: - Time tracking

    private func tick(_ seconds: Double) {
        guard seconds.isFinite else { return }
        let delta = seconds - lastTickTime
        if isPlaying, delta > 0, delta < 2 { listenedSeconds += delta }
        lastTickTime = seconds
        clock.currentTime = seconds

        if let duration = player.currentItem?.duration.seconds, duration.isFinite, duration > 0,
           abs(duration - clock.duration) > 0.5 {
            clock.duration = duration
        }
        if isPlaying, abs(seconds - lastPersistedPosition) >= Self.positionSaveInterval {
            lastPersistedPosition = seconds
            persistPosition()
        }
    }

    /// Counts a play and logs history once a song has been listened to for a few seconds.
    private func finishListeningSession() {
        defer { listenedSeconds = 0 }
        guard let track = sessionTrack, listenedSeconds >= 5 else { return }
        track.playCount += 1
        track.lastPlayedAt = .now
        history.record(trackID: track.id, listenedDuration: listenedSeconds)
        try? context.save()
        onLibraryChanged()
    }

    // MARK: - Interruptions

    private func handleInterruptionBegan() {
        wasPlayingBeforeInterruption = isPlaying
        if isPlaying {
            player.pause()
            isPlaying = false
        }
    }

    private func handleInterruptionEnded(_ shouldResume: Bool) {
        if shouldResume && wasPlayingBeforeInterruption { play() }
        wasPlayingBeforeInterruption = false
    }

    // MARK: - Persistence

    /// Writes the full state (queue, order, modes). Called on structural changes.
    func persistState() {
        let state = stateRow()
        state.currentTrackID = queue.currentID
        state.currentPosition = clock.currentTime
        state.queueTrackIDs = queue.order
        state.originalOrderTrackIDs = queue.originalOrder
        state.currentQueueIndex = queue.index
        state.shuffleEnabled = queue.isShuffled
        state.repeatMode = queue.repeatMode
        state.sourceCollectionID = source.collectionID
        state.sourceName = source.name
        try? context.save()
    }

    /// Cheap update used while playing.
    func persistPosition() {
        stateRow().currentPosition = clock.currentTime
        try? context.save()
    }

    private func stateRow() -> PlaybackState {
        if let cachedState { return cachedState }
        if let existing = try? context.fetch(FetchDescriptor<PlaybackState>()).first {
            cachedState = existing
            return existing
        }
        let state = PlaybackState()
        context.insert(state)
        cachedState = state
        return state
    }

    /// Restores the previous session without starting playback.
    func restoreSession() {
        guard let state = try? context.fetch(FetchDescriptor<PlaybackState>()).first,
              !state.queueTrackIDs.isEmpty else { return }

        // Keep only songs that still exist.
        let ids = Array(Set(state.queueTrackIDs))
        let descriptor = FetchDescriptor<Track>(predicate: #Predicate { ids.contains($0.id) })
        let existing = (try? context.fetch(descriptor)) ?? []
        for track in existing { trackCache[track.id] = track }
        let valid = Set(existing.map(\.id))

        let order = state.queueTrackIDs.filter { valid.contains($0) }
        guard !order.isEmpty else { return }
        let original = state.originalOrderTrackIDs.filter { valid.contains($0) }
        let index = state.currentTrackID.flatMap { order.firstIndex(of: $0) } ?? min(state.currentQueueIndex, order.count - 1)

        queue.restore(order: order, originalOrder: original, index: index,
                      shuffled: state.shuffleEnabled, repeatMode: state.repeatMode)
        source = PlaybackSource(name: state.sourceName, collectionID: state.sourceCollectionID)
        loadCurrent(autoplay: false, startAt: state.currentPosition)
    }

    // MARK: - Helpers

    private func track(for id: UUID) -> Track? {
        if let cached = trackCache[id] { return cached }
        var descriptor = FetchDescriptor<Track>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        let track = try? context.fetch(descriptor).first
        trackCache[id] = track
        return track
    }

    private func markSourcePlayed() {
        guard let collectionID = source.collectionID else { return }
        var descriptor = FetchDescriptor<Playlist>(predicate: #Predicate { $0.id == collectionID })
        descriptor.fetchLimit = 1
        if let playlist = try? context.fetch(descriptor).first {
            playlist.lastPlayedAt = .now
            try? context.save()
            onLibraryChanged()
        }
    }
}
