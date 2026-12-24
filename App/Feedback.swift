import MoonJellyRules
import UIKit

/// The sound and vibration for each thing that happens in the game.
@MainActor
final class Feedback {
    private let sounds = SoundPlayer()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    func tap() {
        sounds.play(.tap)
        vibrate(soft, strength: 0.45)
    }

    func respond(to event: GameEvent) {
        switch event {
        case .point:
            sounds.play(.point)
            vibrate(light, strength: 0.6)
        case .closeShave:
            sounds.play(.closeShave)
            vibrate(rigid, strength: 0.9)
        case .crash:
            sounds.play(.crash)
            vibrate(heavy, strength: 1)
        }
    }

    private func vibrate(_ generator: UIImpactFeedbackGenerator, strength: Double) {
        generator.impactOccurred(intensity: strength)
        // Keeps the next one quick.
        generator.prepare()
    }
}
