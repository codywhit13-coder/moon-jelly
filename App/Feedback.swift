import MoonJellyRules
import UIKit

/// The sound and vibration for each thing that happens in the game.
@MainActor
final class Feedback {
    private let model: GameModel
    private let sounds = SoundPlayer()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    init(model: GameModel) {
        self.model = model
    }

    func tap() {
        play(.tap)
        vibrate(soft, strength: 0.45)
    }

    func respond(to event: GameEvent) {
        switch event {
        case .point:
            play(.point)
            vibrate(light, strength: 0.6)
        case .closeShave:
            play(.closeShave)
            vibrate(rigid, strength: 0.9)
        case .crash:
            play(.crash)
            vibrate(heavy, strength: 1)
        }
    }

    private func play(_ effect: SoundEffect) {
        if model.isSoundOn { sounds.play(effect) }
    }

    private func vibrate(_ generator: UIImpactFeedbackGenerator, strength: Double) {
        guard model.isVibrationOn else { return }
        generator.impactOccurred(intensity: strength)
        // Keeps the next one quick.
        generator.prepare()
    }
}
