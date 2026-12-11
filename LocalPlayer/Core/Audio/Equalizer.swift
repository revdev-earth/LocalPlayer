import AVFoundation
import MediaToolbox
import Observation
import os

/// Equalizer of the app's own playback. It taps each player item, so `AVPlayer`
/// keeps handling the queue, seeking and the lock screen.
@Observable
final class Equalizer {
    var settings: EqualizerSettings {
        didSet {
            guard settings != oldValue else { return }
            shared.update(settings)
            save()
            updateTap()
        }
    }

    /// Presets saved by the user.
    private(set) var customPresets: [EqualizerPreset] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(customPresets), forKey: "equalizer.presets") }
    }

    @ObservationIgnored private let shared: SharedEqualizerSettings
    @ObservationIgnored private weak var currentItem: AVPlayerItem?

    init() {
        let defaults = UserDefaults.standard
        var stored = EqualizerSettings()
        if let gains = defaults.array(forKey: "equalizer.gains") as? [Double], gains.count == stored.gains.count {
            stored.gains = gains.map(Float.init)
        }
        stored.subwoofer = defaults.float(forKey: "equalizer.subwoofer")
        stored.isEnabled = defaults.object(forKey: "equalizer.enabled") as? Bool ?? true
        settings = stored
        customPresets = defaults.data(forKey: "equalizer.presets")
            .flatMap { try? JSONDecoder().decode([EqualizerPreset].self, from: $0) } ?? []
        shared = SharedEqualizerSettings(stored)
    }

    func reset() {
        settings = EqualizerSettings(isEnabled: settings.isEnabled)
    }

    func apply(_ preset: EqualizerPreset) {
        guard preset.gains.count == settings.gains.count else { return }
        settings = EqualizerSettings(isEnabled: true, gains: preset.gains, subwoofer: preset.subwoofer)
    }

    func isSelected(_ preset: EqualizerPreset) -> Bool {
        settings.gains == preset.gains && settings.subwoofer == preset.subwoofer
    }

    /// Saves the current values. Using an existing name replaces that preset.
    func savePreset(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let preset = EqualizerPreset(name: name, gains: settings.gains, subwoofer: settings.subwoofer)
        if let index = customPresets.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            customPresets[index] = preset
        } else {
            customPresets.append(preset)
        }
    }

    func deletePreset(_ preset: EqualizerPreset) {
        customPresets.removeAll { $0.id == preset.id }
    }

    /// The tap only exists while the equalizer changes the sound. Without it the system
    /// plays the file by its own path and the app does no per-sample work.
    private var needsTap: Bool { settings.isEnabled && !settings.isFlat }

    /// Routes the audio of `item` through the equalizer when it has an effect.
    func attach(to item: AVPlayerItem) {
        currentItem = item
        updateTap()
    }

    private func updateTap() {
        guard let item = currentItem else { return }
        guard needsTap else {
            if item.audioMix != nil { item.audioMix = nil }
            return
        }
        guard item.audioMix == nil else { return }
        let shared = shared
        Task {
            guard let track = try? await item.asset.loadTracks(withMediaType: .audio).first,
                  needsTap, item.audioMix == nil,
                  let tap = EqualizerTap.make(shared) else { return }
            let parameters = AVMutableAudioMixInputParameters(track: track)
            parameters.audioTapProcessor = tap
            let mix = AVMutableAudioMix()
            mix.inputParameters = [parameters]
            item.audioMix = mix
        }
    }

    private func save() {
        let defaults = UserDefaults.standard
        defaults.set(settings.gains.map(Double.init), forKey: "equalizer.gains")
        defaults.set(settings.subwoofer, forKey: "equalizer.subwoofer")
        defaults.set(settings.isEnabled, forKey: "equalizer.enabled")
    }
}

/// Settings handed from the interface to the audio thread.
nonisolated final class SharedEqualizerSettings: Sendable {
    private let lock: OSAllocatedUnfairLock<(settings: EqualizerSettings, version: Int)>

    init(_ settings: EqualizerSettings) {
        lock = OSAllocatedUnfairLock(initialState: (settings, 0))
    }

    func update(_ settings: EqualizerSettings) {
        lock.withLock { $0 = (settings, $0.version + 1) }
    }

    /// The settings when they changed since `version`. Never waits, so audio is not stalled.
    func changes(since version: Int) -> (settings: EqualizerSettings, version: Int)? {
        lock.withLockIfAvailable { $0.version == version ? nil : $0 } ?? nil
    }
}

private nonisolated enum EqualizerTap {
    /// State of one tap, only touched by its callbacks.
    final class Context {
        let shared: SharedEqualizerSettings
        var dsp: EqualizerDSP?
        var sampleRate = 44_100.0
        var isInterleaved = false
        var version = -1

        init(_ shared: SharedEqualizerSettings) { self.shared = shared }
    }

    static func make(_ shared: SharedEqualizerSettings) -> MTAudioProcessingTap? {
        let context = Unmanaged.passRetained(Context(shared))
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: context.toOpaque(),
            init: { _, clientInfo, storage in storage.pointee = clientInfo },
            finalize: { tap in
                Unmanaged<Context>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
            },
            prepare: { tap, _, format in
                let context = Unmanaged<Context>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                let description = format.pointee
                let isFloat = description.mFormatFlags & kAudioFormatFlagIsFloat != 0 && description.mBitsPerChannel == 32
                context.dsp = isFloat ? EqualizerDSP(channels: Int(description.mChannelsPerFrame)) : nil
                context.sampleRate = description.mSampleRate
                context.isInterleaved = description.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
                context.version = -1
            },
            unprepare: nil,
            process: { tap, frames, _, buffers, framesOut, flagsOut in
                guard MTAudioProcessingTapGetSourceAudio(tap, frames, buffers, flagsOut, nil, framesOut) == noErr else { return }
                let context = Unmanaged<Context>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                if let changes = context.shared.changes(since: context.version) {
                    context.dsp?.configure(changes.settings, sampleRate: context.sampleRate)
                    context.version = changes.version
                }
                var channel = 0
                for buffer in UnsafeMutableAudioBufferListPointer(buffers) {
                    guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                    let step = context.isInterleaved ? Int(buffer.mNumberChannels) : 1
                    for offset in 0..<step {
                        context.dsp?.process(data + offset, count: framesOut.pointee, step: step, channel: channel)
                        channel += 1
                    }
                }
            }
        )
        var tap: MTAudioProcessingTap?
        let status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
        guard status == noErr else {
            context.release()
            return nil
        }
        return tap
    }
}
