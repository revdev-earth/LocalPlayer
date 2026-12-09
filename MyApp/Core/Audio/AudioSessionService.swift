import AVFoundation

/// Configures the shared `AVAudioSession` (.playback) and reports interruptions and route changes.
final class AudioSessionService {
    var onInterruptionBegan: @MainActor () -> Void = {}
    var onInterruptionEnded: @MainActor (_ shouldResume: Bool) -> Void = { _ in }
    /// The previous output (e.g. headphones) disappeared; playback should pause.
    var onOutputDisconnected: @MainActor () -> Void = {}

    private var observers: [Task<Void, Never>] = []

    func configure() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        startObserving()
    }

    /// Activates the session off the main thread (setActive can block); AVPlayer also activates it when it starts.
    /// The async `activate()` API needs iOS 27, newer than the deployment target.
    func activate() {
        Task.detached(priority: .userInitiated) {
            try? AVAudioSession.sharedInstance().setActive(true)
        }
    }

    private func startObserving() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default

        observers.append(Task { [weak self] in
            for await note in center.notifications(named: AVAudioSession.interruptionNotification) {
                guard let rawType = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: rawType) else { continue }
                switch type {
                case .began:
                    self?.onInterruptionBegan()
                case .ended:
                    let rawOptions = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                    let shouldResume = AVAudioSession.InterruptionOptions(rawValue: rawOptions).contains(.shouldResume)
                    self?.onInterruptionEnded(shouldResume)
                @unknown default:
                    break
                }
            }
        })

        observers.append(Task { [weak self] in
            for await note in center.notifications(named: AVAudioSession.routeChangeNotification) {
                guard let rawReason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else { continue }
                if reason == .oldDeviceUnavailable {
                    self?.onOutputDisconnected()
                }
            }
        })
    }
}
