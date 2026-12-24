import SpriteKit
import SwiftUI

/// Hosts the SpriteKit game inside SwiftUI.
struct GameView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GameViewController {
        GameViewController()
    }

    func updateUIViewController(_ controller: GameViewController, context: Context) {}
}

/// Owns the game view and receives keyboard presses. Taps and trackpad clicks go to the scene.
final class GameViewController: UIViewController {
    private let scene = GameScene(size: CGSize(width: 360, height: 576))

    override var canBecomeFirstResponder: Bool { true }

    override func loadView() {
        let gameView = SKView()
        gameView.preferredFramesPerSecond = 120
        gameView.ignoresSiblingOrder = true
        gameView.isMultipleTouchEnabled = true
        gameView.isAccessibilityElement = true
        gameView.accessibilityIdentifier = "game"
        gameView.accessibilityLabel = "Moon Jelly game. Tap to swim."
        gameView.accessibilityTraits = .allowsDirectInteraction
        view = gameView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(pauseGame),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        // The screen size and sharpness are known from here on.
        guard let gameView = view as? SKView, gameView.scene == nil else { return }
        scene.size = gameView.bounds.size
        gameView.presentScene(scene)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.key?.keyCode == .keyboardSpacebar }) {
            scene.playerInput()
        } else {
            super.pressesBegan(presses, with: event)
        }
    }

    @objc private func pauseGame() {
        scene.pauseRun()
    }
}
