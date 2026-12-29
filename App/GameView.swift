import SpriteKit
import SwiftUI

/// Hosts the SpriteKit game inside SwiftUI.
struct GameView: UIViewControllerRepresentable {
    let model: GameModel
    /// True while another screen is on top.
    let isCovered: Bool

    func makeUIViewController(context: Context) -> GameViewController {
        GameViewController(model: model)
    }

    func updateUIViewController(_ controller: GameViewController, context: Context) {
        controller.isCovered = isCovered
        // The space bar works again after a menu closes.
        if !isCovered { controller.becomeFirstResponder() }
    }
}

/// Owns the game view and receives keyboard presses. Taps and trackpad clicks go to the scene.
final class GameViewController: UIViewController {
    private let scene: GameScene
    /// Nobody looks at the water behind another screen, so it is drawn less often to save power.
    var isCovered = false {
        didSet {
            guard isCovered != oldValue else { return }
            (viewIfLoaded as? SKView)?.preferredFramesPerSecond = framesPerSecond
        }
    }
    private var framesPerSecond: Int {
        #if targetEnvironment(simulator)
            // The Macs that test the game have no real graphics chip, and stall when there is too much to draw.
            return 30
        #else
            return isCovered ? 30 : 120
        #endif
    }

    init(model: GameModel) {
        scene = GameScene(model: model)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("GameViewController is created in code")
    }

    override var canBecomeFirstResponder: Bool { true }

    override func loadView() {
        let gameView = SKView()
        gameView.preferredFramesPerSecond = framesPerSecond
        gameView.ignoresSiblingOrder = true
        gameView.isMultipleTouchEnabled = true
        gameView.isAccessibilityElement = true
        gameView.accessibilityIdentifier = "game"
        gameView.accessibilityLabel = "\(GameName.text) game. Tap to swim."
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
