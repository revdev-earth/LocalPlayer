import Foundation

/// A named set of equalizer values, built in or saved by the user.
nonisolated struct EqualizerPreset: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var gains: [Float]
    var subwoofer: Float = 0

    /// Starting points based on commonly published 10-band settings. Names are localization keys.
    static let builtIn: [EqualizerPreset] = [
        EqualizerPreset(name: "Rap", gains: [5, 5, 3, 1, -1, -1, 1, 1, 2, 2]),
        EqualizerPreset(name: "Rock", gains: [4, 3, 2, 0, -1, -1, 1, 3, 4, 4]),
        EqualizerPreset(name: "Classical", gains: [3, 2, 1, 0, 0, 0, -1, 1, 2, 3]),
        EqualizerPreset(name: "Vocal", gains: [-2, -2, -1, 1, 3, 4, 4, 3, 1, 0]),
        EqualizerPreset(name: "Soft", gains: [0, 0, 0, 0, 0, 0, -1, -2, -3, -4]),
    ]
}
