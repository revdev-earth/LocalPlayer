import Foundation

/// What the user chose in the equalizer.
nonisolated struct EqualizerSettings: Equatable, Sendable {
    static let frequencies: [Double] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let maxGain: Float = 12

    var isEnabled = true
    /// Gain in dB of each band in `frequencies`.
    var gains = [Float](repeating: 0, count: EqualizerSettings.frequencies.count)
    /// Extra low bass, 0...1.
    var subwoofer: Float = 0

    var isFlat: Bool { subwoofer == 0 && gains.allSatisfy { $0 == 0 } }
}

/// Second-order filter (RBJ Audio EQ Cookbook).
nonisolated struct Biquad {
    var b0: Float = 1, b1: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0

    var isIdentity: Bool { b0 == 1 && b1 == 0 && b2 == 0 && a1 == 0 && a2 == 0 }

    static func peaking(frequency: Double, sampleRate: Double, gain: Double, q: Double = 1.41) -> Biquad {
        guard gain != 0, frequency < sampleRate * 0.45 else { return Biquad() }
        let a = pow(10, gain / 40)
        let w = 2 * Double.pi * frequency / sampleRate
        let alpha = sin(w) / (2 * q)
        return normalized(1 + alpha * a, -2 * cos(w), 1 - alpha * a,
                          1 + alpha / a, -2 * cos(w), 1 - alpha / a)
    }

    static func lowShelf(frequency: Double, sampleRate: Double, gain: Double) -> Biquad {
        guard gain != 0 else { return Biquad() }
        let a = pow(10, gain / 40)
        let w = 2 * Double.pi * frequency / sampleRate
        let c = cos(w)
        let beta = 2 * a.squareRoot() * sin(w) / 2 * 2.0.squareRoot()
        return normalized(a * ((a + 1) - (a - 1) * c + beta),
                          2 * a * ((a - 1) - (a + 1) * c),
                          a * ((a + 1) - (a - 1) * c - beta),
                          (a + 1) + (a - 1) * c + beta,
                          -2 * ((a - 1) + (a + 1) * c),
                          (a + 1) + (a - 1) * c - beta)
    }

    private static func normalized(_ b0: Double, _ b1: Double, _ b2: Double,
                                   _ a0: Double, _ a1: Double, _ a2: Double) -> Biquad {
        Biquad(b0: Float(b0 / a0), b1: Float(b1 / a0), b2: Float(b2 / a0), a1: Float(a1 / a0), a2: Float(a2 / a0))
    }
}

/// Filter chain with its own memory per channel. Memory is allocated up front so that
/// nothing is allocated while audio is being processed.
nonisolated struct EqualizerDSP {
    private static let filterCount = EqualizerSettings.frequencies.count + 1
    private static let subwooferFrequency = 80.0
    private static let subwooferMaxGain: Float = 10

    private var filters = [Biquad](repeating: Biquad(), count: EqualizerDSP.filterCount)
    private var state: [SIMD2<Float>]
    /// Slots of the filters that change the sound; the others are skipped.
    private var activeSlots = [Int](repeating: 0, count: EqualizerDSP.filterCount)
    private var activeCount = 0
    private let channels: Int
    private(set) var isActive = false
    private var preamp: Float = 1

    init(channels: Int) {
        self.channels = max(channels, 1)
        state = [SIMD2<Float>](repeating: .zero, count: self.channels * EqualizerDSP.filterCount)
    }

    mutating func configure(_ settings: EqualizerSettings, sampleRate: Double) {
        isActive = settings.isEnabled && !settings.isFlat
        let boost = max(settings.gains.max() ?? 0, settings.subwoofer * EqualizerDSP.subwooferMaxGain, 0)
        preamp = pow(10, -boost / 20)
        for (index, frequency) in EqualizerSettings.frequencies.enumerated() {
            filters[index] = .peaking(frequency: frequency, sampleRate: sampleRate, gain: Double(settings.gains[index]))
        }
        filters[EqualizerDSP.filterCount - 1] = .lowShelf(
            frequency: EqualizerDSP.subwooferFrequency, sampleRate: sampleRate,
            gain: Double(settings.subwoofer * EqualizerDSP.subwooferMaxGain))

        activeCount = 0
        for slot in 0..<EqualizerDSP.filterCount {
            if filters[slot].isIdentity {
                // A filter that comes back later must not start from stale memory.
                for channel in 0..<channels { state[channel * EqualizerDSP.filterCount + slot] = .zero }
            } else {
                activeSlots[activeCount] = slot
                activeCount += 1
            }
        }
    }

    /// Filters `count` samples of one channel in place. `step` is 2 or more for interleaved audio.
    mutating func process(_ samples: UnsafeMutablePointer<Float>, count: Int, step: Int, channel: Int) {
        guard isActive, channel < channels else { return }
        for i in 0..<count { samples[i * step] *= preamp }
        for k in 0..<activeCount {
            let index = activeSlots[k]
            let f = filters[index]
            var z = state[channel * EqualizerDSP.filterCount + index]
            for i in 0..<count {
                let x = samples[i * step]
                let y = f.b0 * x + z.x
                z.x = f.b1 * x - f.a1 * y + z.y
                z.y = f.b2 * x - f.a2 * y
                samples[i * step] = y
            }
            state[channel * EqualizerDSP.filterCount + index] = z
        }
        // Rounds off peaks that boosting would otherwise clip harshly.
        for i in 0..<count {
            let x = samples[i * step]
            let level = abs(x)
            if level > 0.9 { samples[i * step] = copysign(0.9 + 0.1 * tanh((level - 0.9) / 0.1), x) }
        }
    }
}
