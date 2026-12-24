import MoonJellyRules
import SpriteKit

/// Draws the current `GameState` with placeholder shapes. It makes no gameplay decisions.
final class GameScene: SKScene {
    private var game = GameState(seed: UInt64.random(in: .min ... .max))
    private var clock = StepClock()
    private var lastFrameTime: TimeInterval?
    private var isRunPaused = false
    private let bestScores = BestScoreStore()
    private var isNewBest = false

    /// Everything measured in play-area units. Scaled and centered as one piece.
    private let world = SKNode()
    private let jelly = SKShapeNode(circleOfRadius: Config.jellyRadius + 2)
    private let sand = SKSpriteNode(color: Palette.sand, size: .zero)
    private let ceiling = SKSpriteNode(color: Palette.ceiling, size: .zero)
    private let leftScenery = SKSpriteNode(color: Palette.scenery, size: .zero)
    private let rightScenery = SKSpriteNode(color: Palette.scenery, size: .zero)
    private let message = PanelLabel(fontSize: 22, textColor: Palette.text, panelColor: Palette.panel)
    private let scoreLabel = PanelLabel(fontSize: 30, textColor: Palette.text, panelColor: Palette.panel)
    private let closeLabel = PanelLabel(fontSize: 17, textColor: Palette.text, panelColor: Palette.closePanel)
    private var rockNodes: [(lower: SKSpriteNode, upper: SKSpriteNode)] = []

    /// Extra scenery height above and below the play area, in play-area units.
    private var verticalMargin = 0.0

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = Palette.water
        buildWorld()
        layOut()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("GameScene is created in code")
    }

    // MARK: Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for _ in touches { playerInput() }
    }

    /// One tap, trackpad click or space bar press.
    func playerInput() {
        if isRunPaused {
            isRunPaused = false
            clock.reset()
        }
        game.pulse()
    }

    func pauseRun() {
        if game.phase == .running { isRunPaused = true }
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let frameTime = currentTime - (lastFrameTime ?? currentTime)
        lastFrameTime = currentTime
        if !isRunPaused {
            for _ in 0..<clock.advance(by: frameTime) {
                if let event = game.step() { respond(to: event) }
            }
        }
        draw()
    }

    private func respond(to event: GameEvent) {
        switch event {
        case .point: break
        case .closeShave: showCloseShave()
        case .crash: isNewBest = bestScores.record(game.score)
        }
    }

    private func showCloseShave() {
        closeLabel.show("Close! +\(Config.closeGapPoints)")
        // Above the jelly, but never on top of the score.
        let y = min(game.jelly.y + 42, Config.playHeight - 90)
        closeLabel.position = CGPoint(x: Config.jellyX, y: y)
        closeLabel.alpha = 1
        closeLabel.removeAllActions()
        closeLabel.run(.sequence([.wait(forDuration: 0.5), .fadeOut(withDuration: 0.25)]))
    }

    // MARK: Drawing

    private func buildWorld() {
        addChild(world)

        for node in [sand, ceiling, leftScenery, rightScenery] {
            node.anchorPoint = .zero
            world.addChild(node)
        }
        sand.zPosition = 2
        ceiling.zPosition = 0
        leftScenery.zPosition = 10
        rightScenery.zPosition = 10

        jelly.fillColor = Palette.jelly
        jelly.strokeColor = .white
        jelly.lineWidth = 1.5
        jelly.zPosition = 3
        world.addChild(jelly)

        message.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight * 0.76)
        scoreLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 34)
        closeLabel.alpha = 0
        for label in [message, scoreLabel, closeLabel] {
            label.zPosition = 11
            world.addChild(label)
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layOut()
    }

    private func layOut() {
        let layout = PlayAreaLayout(screenWidth: size.width, screenHeight: size.height)
        world.setScale(layout.scale)
        world.position = CGPoint(x: layout.originX, y: layout.originY)
        verticalMargin = layout.verticalMargin

        let side = layout.sideMargin
        // Two extra units hide thin edges caused by rounding.
        let bottom = -verticalMargin - 2
        let fullHeight = Config.playHeight + verticalMargin * 2 + 4
        sand.position = CGPoint(x: 0, y: bottom)
        sand.size = CGSize(width: Config.playWidth, height: Config.floorHeight - bottom)
        ceiling.position = CGPoint(x: 0, y: Config.playHeight)
        ceiling.size = CGSize(width: Config.playWidth, height: verticalMargin)

        // These cover rocks outside the play area, so a wider screen never shows more of what is coming.
        leftScenery.position = CGPoint(x: -side - 2, y: bottom)
        leftScenery.size = CGSize(width: side + 2, height: fullHeight)
        rightScenery.position = CGPoint(x: Config.playWidth, y: bottom)
        rightScenery.size = CGSize(width: max(side, Config.rockSpacing), height: fullHeight)
    }

    private func draw() {
        // Draw between the last two steps, so motion stays smooth at any frame rate.
        let blend = game.phase == .running ? clock.blend : 1
        let y = game.previousJellyY + (game.jelly.y - game.previousJellyY) * blend
        jelly.position = CGPoint(x: Config.jellyX, y: y)
        jelly.fillColor = game.phase == .over ? Palette.crashedJelly : Palette.jelly

        let rockOffset = game.reef.speed * Config.timestep * (1 - blend)
        drawRocks(offset: rockOffset)

        message.show(messageText)
        scoreLabel.show(game.phase == .ready ? "" : "\(game.score)")
    }

    private func drawRocks(offset: Double) {
        while rockNodes.count < game.reef.rocks.count { addRockNodes() }

        for (index, nodes) in rockNodes.enumerated() {
            let isUsed = index < game.reef.rocks.count
            nodes.lower.isHidden = !isUsed
            nodes.upper.isHidden = !isUsed
            guard isUsed else { continue }

            let rock = game.reef.rocks[index]
            let x = rock.left + offset
            nodes.lower.position = CGPoint(x: x, y: 0)
            nodes.lower.size = CGSize(width: Config.rockWidth, height: rock.gapBottom)
            nodes.upper.position = CGPoint(x: x, y: rock.gapTop)
            nodes.upper.size = CGSize(
                width: Config.rockWidth,
                height: Config.playHeight + verticalMargin - rock.gapTop
            )
        }
    }

    private func addRockNodes() {
        let lower = SKSpriteNode(color: Palette.rock, size: .zero)
        let upper = SKSpriteNode(color: Palette.rock, size: .zero)
        for node in [lower, upper] {
            node.anchorPoint = .zero
            node.zPosition = 1
            world.addChild(node)
        }
        rockNodes.append((lower, upper))
    }

    private var messageText: String {
        if isRunPaused { return "Paused\nTap to continue" }
        switch game.phase {
        case .ready: return bestScores.best > 0 ? "Best \(bestScores.best)\nTap to swim" : "Tap to swim"
        case .running: return ""
        case .over: return (isNewBest ? "New best!" : "Best \(bestScores.best)") + "\nTap to play again"
        }
    }
}

private enum Palette {
    static let water = SKColor(red: 0.98, green: 0.66, blue: 0.55, alpha: 1)
    static let ceiling = SKColor(red: 0.99, green: 0.76, blue: 0.65, alpha: 1)
    static let sand = SKColor(red: 0.62, green: 0.36, blue: 0.40, alpha: 1)
    static let rock = SKColor(red: 0.29, green: 0.13, blue: 0.27, alpha: 1)
    static let scenery = SKColor(red: 0.80, green: 0.46, blue: 0.45, alpha: 1)
    static let jelly = SKColor(red: 0.25, green: 0.78, blue: 0.76, alpha: 1)
    static let crashedJelly = SKColor(red: 0.62, green: 0.70, blue: 0.72, alpha: 1)
    static let text = SKColor(red: 0.29, green: 0.13, blue: 0.27, alpha: 1)
    static let panel = SKColor(red: 1.00, green: 0.93, blue: 0.87, alpha: 0.94)
    static let closePanel = SKColor(red: 0.62, green: 0.94, blue: 0.90, alpha: 0.96)
}
