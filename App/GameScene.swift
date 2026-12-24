import MoonJellyRules
import SpriteKit

/// Draws the current `GameState`. It makes no gameplay decisions.
final class GameScene: SKScene {
    private var game = GameState(seed: UInt64.random(in: .min ... .max))
    private var clock = StepClock()
    private var lastFrameTime: TimeInterval?
    private var isRunPaused = false
    private let model: GameModel
    private let feedback: Feedback
    /// Follows the Reduce Motion setting. Rocks and the sea floor still move, because they are the game.
    private var isCalm = UIAccessibility.isReduceMotionEnabled

    /// Everything measured in play-area units. Scaled and centered as one piece.
    private let world = SKNode()
    private let scenery = Scenery()
    private let jelly = JellyNode()
    private var rockPictures: [SKTexture] = []
    private var rockNodes: [(lower: SKSpriteNode, upper: SKSpriteNode)] = []
    private var bubblePicture: SKTexture?
    private let scoreLabel = OutlinedLabel(fontSize: 46)
    private let targetLabel = OutlinedLabel(fontSize: 17)
    private let closeLabel = PanelLabel(fontSize: 17, panelColor: Palette.closePanel)

    // Only for animation. None of this affects the rules.
    private var animationTime = 0.0
    private var timeSincePulse = 10.0
    private var distance = 0.0
    /// Time left until the pictures are redrawn for a new window size.
    private var redrawDelay = 0.0

    init(model: GameModel) {
        self.model = model
        feedback = Feedback(model: model)
        super.init(size: CGSize(width: Config.playWidth, height: Config.playHeight))
        scaleMode = .resizeFill
        backgroundColor = Palette.waterLow
        buildWorld()
        model.pauseRun = { [weak self] in self?.pauseRun() }
        model.goHome = { [weak self] in self?.goHome() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateMotion),
            name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    @objc private func updateMotion() {
        isCalm = UIAccessibility.isReduceMotionEnabled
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
        guard model.sheet == nil else { return }
        if isRunPaused {
            isRunPaused = false
            world.isPaused = false
            clock.reset()
        }
        guard game.pulse() else { return }
        timeSincePulse = 0
        feedback.tap()
        for offset in [-7.0, 1, 6] { addBubble(x: offset, y: -14) }
    }

    func pauseRun() {
        guard game.phase == .running else { return }
        isRunPaused = true
        world.isPaused = true
        #if DEBUG
            autoplayScore = 0
        #endif
    }

    /// Leaving a run early still counts its score.
    private func goHome() {
        if game.phase == .running { model.finish(game.result(date: .now)) }
        game.returnToStart()
        isRunPaused = false
        world.isPaused = false
        clock.reset()
        timeSincePulse = 10
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let passed = min(max(currentTime - (lastFrameTime ?? currentTime), 0), Config.maxFrameTime)
        lastFrameTime = currentTime
        redrawIfNeeded(after: passed)
        if !isRunPaused {
            #if DEBUG
                autoplay()
            #endif
            advance(by: passed)
        }
        draw()
    }

    private func advance(by passed: Double) {
        animationTime += passed
        timeSincePulse += passed
        // A gentle drift before the first tap.
        if game.phase == .ready, !isCalm { distance += passed * 20 }

        for _ in 0..<clock.advance(by: passed) {
            if game.phase == .running { distance += game.reef.speed * Config.timestep }
            if let event = game.step() { respond(to: event) }
        }
    }

    private func respond(to event: GameEvent) {
        feedback.respond(to: event)
        switch event {
        case .point: break
        case .closeShave: showCloseShave()
        case .crash:
            model.finish(game.result(date: .now))
            // Heard by VoiceOver users, who cannot see the score.
            UIAccessibility.post(notification: .announcement, argument: "Score \(game.score)")
            for _ in 0..<9 { addBubble(x: .random(in: -14...14), y: .random(in: -12...12)) }
        }
    }

    private func showCloseShave() {
        closeLabel.show("Close! +\(Config.closeGapPoints)")
        closeLabel.alpha = 1
        closeLabel.removeAllActions()
        closeLabel.run(.sequence([.wait(forDuration: 0.5), .fadeOut(withDuration: 0.25)]))
    }

    /// A small bubble that drifts up and away. The position is relative to the jelly.
    private func addBubble(x: Double, y: Double) {
        guard !isCalm else { return }
        let bubble = SKSpriteNode(texture: bubblePicture)
        let size = Double.random(in: 3...7)
        bubble.size = CGSize(width: size, height: size)
        bubble.position = CGPoint(x: Config.jellyX + x, y: game.jelly.y + y)
        bubble.zPosition = 7
        world.addChild(bubble)
        let drift = SKAction.moveBy(x: -56, y: .random(in: 8...40), duration: 0.8)
        bubble.run(.sequence([.group([drift, .fadeOut(withDuration: 0.8)]), .removeFromParent()]))
    }

    #if DEBUG
        /// A simulated player for screenshots. `-autoplay 10` swims until it has 10 points or is paused.
        private var autoplayScore = UserDefaults.standard.integer(forKey: "autoplay")

        private func autoplay() {
            guard game.score < autoplayScore, let rock = game.reef.nextRock else { return }
            let isLow = game.jelly.y + game.jelly.velocity * 0.04 < rock.gapBottom + 27
            if game.phase != .running || (isLow && timeSincePulse > 0.1) { playerInput() }
        }
    #endif

    // MARK: Layout

    private func buildWorld() {
        addChild(world)
        world.addChild(scenery)
        jelly.zPosition = 8
        world.addChild(jelly)

        scoreLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 38)
        targetLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 74)
        closeLabel.alpha = 0
        for label in [scoreLabel, targetLabel, closeLabel] {
            label.zPosition = 11
            world.addChild(label)
        }
        // Behind the jelly, so the player can always see it.
        closeLabel.zPosition = 7.2
    }

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        layOut()
        drawPictures()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard view != nil, size != oldSize else { return }
        layOut()
        // Drawing takes a moment, so wait until the window stops changing.
        redrawDelay = 0.2
    }

    private func layOut() {
        let layout = PlayAreaLayout(screenWidth: size.width, screenHeight: size.height)
        world.setScale(layout.scale)
        world.position = CGPoint(x: layout.originX, y: layout.originY)
        scenery.layOut(sideMargin: layout.sideMargin, verticalMargin: layout.verticalMargin)
    }

    private func redrawIfNeeded(after passed: Double) {
        guard redrawDelay > 0 else { return }
        redrawDelay -= passed
        if redrawDelay <= 0 { drawPictures() }
    }

    /// Draws every picture at the exact size it appears on this screen.
    private func drawPictures() {
        guard let view else { return }
        let scale = world.xScale * max(1, view.traitCollection.displayScale)
        scenery.drawPictures(scale: scale)
        jelly.drawPictures(scale: scale)
        rockPictures = Art.rocks(scale: scale)
        bubblePicture = Art.bubble(scale: scale)
    }

    // MARK: Drawing

    private func draw() {
        // Draw between the last two steps, so motion stays smooth at any frame rate.
        let blend = game.phase == .running ? clock.blend : 1
        let behind = game.reef.speed * Config.timestep * (1 - blend)
        let y = game.previousJellyY + (game.jelly.y - game.previousJellyY) * blend
        jelly.position = CGPoint(x: Config.jellyX, y: y)
        // Follows the jelly, but stays below the score.
        closeLabel.position = CGPoint(x: Config.jellyX, y: min(y + 44, Config.playHeight - 122))
        jelly.wear(model.color)
        jelly.update(
            velocity: game.jelly.velocity, time: animationTime, sincePulse: timeSincePulse,
            hasCrashed: game.phase == .over, isCalm: isCalm)
        scenery.update(distance: max(0, distance - behind), time: animationTime, isCalm: isCalm)
        drawRocks(offset: behind)

        scoreLabel.isHidden = game.phase == .ready
        scoreLabel.show("\(game.score)")
        let target = NextTarget.choose(score: game.score, rivals: model.gameCenter.rivals)
        targetLabel.isHidden = game.phase != .running || isRunPaused || target == nil
        targetLabel.show(target?.text ?? "")

        let screen = currentScreen
        if model.screen != screen { model.screen = screen }
    }

    private func drawRocks(offset: Double) {
        guard !rockPictures.isEmpty else { return }
        while rockNodes.count < game.reef.rocks.count { addRockNodes() }

        for (index, nodes) in rockNodes.enumerated() {
            let isUsed = index < game.reef.rocks.count
            nodes.lower.isHidden = !isUsed
            nodes.upper.isHidden = !isUsed
            guard isUsed else { continue }

            let rock = game.reef.rocks[index]
            let center = rock.left + Config.rockWidth / 2 + offset
            let picture = rockPictures[rock.number % rockPictures.count]
            // Mirroring makes neighbors look different.
            let mirror: CGFloat = rock.number.isMultiple(of: 2) ? 1 : -1
            nodes.lower.texture = picture
            nodes.lower.xScale = mirror
            nodes.lower.position = CGPoint(x: center, y: rock.gapBottom + Art.rockPad)
            nodes.upper.texture = picture
            nodes.upper.xScale = -mirror
            nodes.upper.position = CGPoint(x: center, y: rock.gapTop - Art.rockPad)
        }
    }

    private func addRockNodes() {
        let size = CGSize(width: Art.rockWidth, height: Art.rockHeight)
        let lower = SKSpriteNode(color: .clear, size: size)
        let upper = SKSpriteNode(color: .clear, size: size)
        for node in [lower, upper] {
            // The picture hangs from the edge of the opening.
            node.anchorPoint = CGPoint(x: 0.5, y: 1)
            node.zPosition = 5
            world.addChild(node)
        }
        // Upside down, so it grows upward.
        upper.yScale = -1
        rockNodes.append((lower, upper))
    }

    private var currentScreen: GameModel.Screen {
        if isRunPaused { return .paused }
        switch game.phase {
        case .ready: return .home
        case .running: return .playing
        // The menu appears once a tap can start a new run, so a panic tap never hits a button.
        case .over: return game.canRestart ? .gameOver : .playing
        }
    }
}
