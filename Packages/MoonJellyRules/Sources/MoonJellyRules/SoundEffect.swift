import Foundation

/// The game's sounds, built from simple waves instead of recordings.
public enum SoundEffect: CaseIterable, Sendable {
    case tap, point, closeShave, crash

    /// The finished sound. Values stay between -1 and 1.
    public func samples(sampleRate: Double) -> [Float] {
        let notes = self.notes
        let length = notes.map { $0.start + $0.duration }.max() ?? 0
        var samples = [Double](repeating: 0, count: Int(length * sampleRate))
        for note in notes { note.add(to: &samples, sampleRate: sampleRate) }
        return samples.map { Float($0) }
    }

    private var notes: [Note] {
        switch self {
        case .tap:
            [Note(start: 0, duration: 0.11, pitch: 290, endPitch: 540, volume: 0.24)]
        case .point:
            [
                Note(start: 0, duration: 0.14, pitch: 784, volume: 0.24),
                Note(start: 0.07, duration: 0.24, pitch: 1175, volume: 0.24),
            ]
        case .closeShave:
            [1047, 1319, 1568, 2093].enumerated().map { index, pitch in
                Note(start: Double(index) * 0.05, duration: 0.26, pitch: pitch, volume: 0.2)
            }
        case .crash:
            [
                Note(start: 0, duration: 0.4, pitch: 210, endPitch: 58, volume: 0.55),
                Note(start: 0, duration: 0.22, pitch: 0, volume: 0.9, isNoise: true),
            ]
        }
    }
}

private struct Note {
    let start: Double
    let duration: Double
    let pitch: Double
    let endPitch: Double
    let volume: Double
    let isNoise: Bool

    init(
        start: Double, duration: Double, pitch: Double, endPitch: Double? = nil, volume: Double,
        isNoise: Bool = false
    ) {
        self.start = start
        self.duration = duration
        self.pitch = pitch
        self.endPitch = endPitch ?? pitch
        self.volume = volume
        self.isNoise = isNoise
    }

    func add(to samples: inout [Double], sampleRate: Double) {
        let first = Int(start * sampleRate)
        let count = min(Int(duration * sampleRate), samples.count - first)
        var phase = 0.0
        var random = SeededRandom(seed: 7)
        var rumble = 0.0
        for index in 0..<count {
            let progress = Double(index) / Double(count)
            // A quick rise and a fade to silence, so there are no clicks.
            let rise = min(1, Double(index) / sampleRate / 0.004)
            let loudness = volume * rise * exp(-4 * progress) * (1 - progress)
            phase += 2 * .pi * (pitch + (endPitch - pitch) * progress) / sampleRate

            if isNoise {
                // Smoothed noise sounds like a soft thud instead of a hiss.
                rumble += (Double.random(in: -1...1, using: &random) - rumble) * 0.12
                samples[first + index] += loudness * rumble
            } else {
                samples[first + index] += loudness * (sin(phase) + 0.2 * sin(2 * phase)) / 1.2
            }
        }
    }
}
