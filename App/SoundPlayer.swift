import AVFoundation
import MoonJellyRules
import UIKit

/// Plays the short game sounds. The game carries on silently if sound is not available.
@MainActor
final class SoundPlayer {
    private let engine = AVAudioEngine()
    private var buffers: [SoundEffect: AVAudioPCMBuffer] = [:]
    /// Several players, so sounds can overlap.
    private var voices: [AVAudioPlayerNode] = []
    private var nextVoice = 0

    init() {
        // Ambient sound respects the silent switch and leaves the player's own music playing.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        guard
            engine.outputNode.outputFormat(forBus: 0).sampleRate > 0,
            let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        else { return }

        for effect in SoundEffect.allCases {
            buffers[effect] = Self.buffer(for: effect, format: format)
        }
        for _ in 0..<5 {
            let voice = AVAudioPlayerNode()
            engine.attach(voice)
            engine.connect(voice, to: engine.mainMixerNode, format: format)
            voices.append(voice)
        }
        start()

        // Calls and new headphones stop the engine.
        let restartReasons = [
            Notification.Name.AVAudioEngineConfigurationChange,
            UIApplication.didBecomeActiveNotification,
            AVAudioSession.mediaServicesWereResetNotification,
        ]
        for reason in restartReasons {
            NotificationCenter.default.addObserver(forName: reason, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.start() }
            }
        }
        // An alarm or a declined call can stop the sound while the game stays in front.
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard type == AVAudioSession.InterruptionType.ended.rawValue else { return }
            MainActor.assumeIsolated { self?.start() }
        }
    }

    func play(_ effect: SoundEffect) {
        guard engine.isRunning, let buffer = buffers[effect] else { return }
        let voice = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        voice.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    private func start() {
        guard !engine.isRunning else { return }
        do {
            try engine.start()
            for voice in voices { voice.play() }
        } catch {
            // Tried again when the app next becomes active.
        }
    }

    private static func buffer(for effect: SoundEffect, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let samples = effect.samples(sampleRate: format.sampleRate)
        let count = AVAudioFrameCount(samples.count)
        guard
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
            let channel = buffer.floatChannelData?[0]
        else { return nil }
        buffer.frameLength = count
        for (index, sample) in samples.enumerated() { channel[index] = sample }
        return buffer
    }
}
