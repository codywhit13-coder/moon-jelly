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
    private let particles = Particles()
    private let trail = PremiumTrail()
    private let impact = SKSpriteNode()
    private var lowerRockPictures: [SKTexture] = []
    private var upperRockPictures: [SKTexture] = []
    /// The style of the pictures drawn so far.
    private var reef: ReefStyle
    private var rockNodes: [(lower: SKSpriteNode, upper: SKSpriteNode)] = []
    private let scoreLabel = OutlinedLabel(
        fontSize: 52, face: .score, color: .white, edge: Palette.bark, outline: 6, drop: 4)
    private let targetLabel = OutlinedLabel(fontSize: 16, face: .words, color: Palette.apricot)
    private let pointLabel = OutlinedLabel(fontSize: 21)
    private let closeLabel = OutlinedLabel(fontSize: 23, color: Palette.closeCall)
    private let placeLabel = OutlinedLabel(fontSize: 21, color: Palette.closeCall)
    private var labels: [OutlinedLabel] { [scoreLabel, targetLabel, pointLabel, closeLabel, placeLabel] }

    // Only for animation. None of this affects the rules.
    private var animationTime = 0.0
    private var timeSincePulse = 10.0
    private var timeSincePoint = 10.0
    private var timeSinceCrash = 10.0
    /// Time left in the short freeze after hitting something.
    private var freeze = 0.0
    /// Where the play area sits when it is not shaking.
    private var origin = CGPoint.zero
    private var distance = 0.0
    /// Time left until the pictures are redrawn for a new window size.
    private var redrawDelay = 0.0

    init(model: GameModel) {
        self.model = model
        feedback = Feedback(model: model)
        reef = model.reef
        super.init(size: CGSize(width: Config.playWidth, height: Config.playHeight))
        scaleMode = .resizeFill
        buildWorld()
        model.play = { [weak self] in self?.playerInput() }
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
        guard !model.isCovered else { return }
        if isRunPaused {
            isRunPaused = false
            clock.reset()
        }
        // Players in the contest get a reef from its server. Everyone else gets a random one.
        let newSeed = game.isWaitingToStart ? model.contest.startRun() ?? .random(in: .min ... .max) : nil
        let wasOver = game.phase == .over
        guard game.pulse(newSeed: newSeed) else { return }
        if wasOver { scenery.restart(isNewRun: true) }
        // At once, so an ad that is about to open sees that a run has started.
        updateScreen()
        timeSincePulse = 0
        timeSinceCrash = 10
        feedback.tap()
        puff()
    }

    func pauseRun() {
        guard game.phase == .running else { return }
        isRunPaused = true
        model.keep(game)
        #if DEBUG
            autoplayScore = 0
        #endif
    }

    /// Leaving a run early still counts its score.
    private func goHome() {
        if game.phase == .running { model.finish(game) }
        model.updateColor()
        game.returnToStart()
        isRunPaused = false
        clock.reset()
        particles.clear()
        trail.clear()
        scenery.restart(isNewRun: false)
        timeSincePulse = 10
        timeSincePoint = 10
        timeSinceCrash = 10
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let passed = min(max(currentTime - (lastFrameTime ?? currentTime), 0), Config.maxFrameTime)
        lastFrameTime = currentTime
        redrawIfNeeded(after: passed)
        if !isRunPaused {
            if freeze > 0 { freeze -= passed } else { advance(by: passed) }
        }
        draw()
    }

    private func advance(by passed: Double) {
        animationTime += passed
        timeSincePulse += passed
        timeSincePoint += passed
        timeSinceCrash += passed
        if game.phase == .ready { distance += passed * reefSpeed }
        particles.advance(by: passed)

        for _ in 0..<clock.advance(by: passed) {
            #if DEBUG
                autoplay()
            #endif
            if game.phase == .running { distance += game.reef.speed * Config.timestep }
            if let event = game.step() { respond(to: event) }
            if freeze > 0 { break }
        }
        jelly.advance(
            by: passed, motion: motion, room: game.jelly.y - Config.floorHeight - 12)
        scenery.advance(
            by: passed,
            moment: .init(
                score: game.score, isRunning: game.phase == .running, jellyY: game.jelly.y, speed: reefSpeed,
                isCalm: isCalm))
        if let look = jelly.premiumLook, !isCalm {
            trail.advance(by: passed, jelly: game.phase == .over ? nil : jellyPoint, look: look, speed: reefSpeed)
        } else {
            trail.clear()
        }
    }

    /// How fast the reef moves by on screen.
    private var reefSpeed: Double {
        switch game.phase {
        case .ready: isCalm ? 0 : Self.driftSpeed
        case .running: game.reef.speed
        case .over: 0
        }
    }
    /// A gentle drift before the first tap.
    private static let driftSpeed = 26.0

    private var motion: JellyNode.Motion {
        JellyNode.Motion(
            velocity: game.jelly.velocity, time: animationTime, sincePulse: timeSincePulse,
            sinceCrash: game.phase == .over ? timeSinceCrash : nil, isWaiting: game.phase == .ready,
            isCalm: isCalm)
    }

    private func respond(to event: GameEvent) {
        feedback.respond(to: event)
        switch event {
        case .point: celebrate(isClose: false)
        case .closeShave: celebrate(isClose: true)
        case .crash:
            model.finish(game)
            // Heard by VoiceOver users, who cannot see the score.
            UIAccessibility.post(notification: .announcement, argument: "Score \(game.score)")
            crash()
        }
    }

    // MARK: Effects

    private var jellyPoint: CGPoint { CGPoint(x: Config.jellyX, y: game.jelly.y) }

    private func puff() {
        guard !isCalm else { return }
        if let look = jelly.premiumLook {
            trail.pulse(from: jellyPoint, look: look)
            return
        }
        for _ in 0..<2 {
            particles.emit(
                .puff, from: jellyPoint,
                .init(
                    offset: CGVector(dx: Double.random(in: -9...5), dy: -15.0),
                    velocity: CGVector(dx: Double.random(in: -90 ... -40), dy: Double.random(in: -90 ... -40)),
                    size: .random(in: 9...13), life: 0.42, growth: 0.7))
        }
        for _ in 0..<3 {
            particles.emit(
                .bubble, from: jellyPoint,
                .init(
                    offset: CGVector(dx: Double.random(in: -8...8), dy: -18.0),
                    velocity: CGVector(dx: Double.random(in: -85 ... -45), dy: Double.random(in: -40...30)),
                    size: .random(in: 4...8), life: 0.8, lift: 90))
        }
    }

    private func celebrate(isClose: Bool) {
        timeSincePoint = 0
        pointLabel.show("+\(Config.gapPoints)")
        closeLabel.show("Close! +\(Config.closeGapPoints)")
        pointLabel.isHidden = isClose
        closeLabel.isHidden = !isClose
        guard !isCalm else { return }
        particles.burst(
            .spark, count: isClose ? 10 : 5, speed: isClose ? 130 : 95, from: jellyPoint
        ) {
            .init(
                velocity: .zero, size: isClose ? .random(in: 10...17) : .random(in: 8...13),
                life: 0.5, spin: .random(in: -5...5))
        }
    }

    private func crash() {
        timeSinceCrash = 0
        timeSincePoint = 10
        guard !isCalm else { return }
        freeze = Juice.hitStop
        impact.position = CGPoint(x: Config.jellyX + 10, y: game.jelly.y)
        particles.burst(.shard, count: 9, speed: 190, from: jellyPoint) {
            .init(
                velocity: .zero, size: .random(in: 7...13), life: 0.6, lift: -520,
                spin: .random(in: -9...9))
        }
        particles.burst(.bubble, count: 7, speed: 80, from: jellyPoint) {
            .init(velocity: .zero, size: .random(in: 5...10), life: 0.9, lift: 90)
        }
    }

    /// The shake, the flash and the score that pops up. Reduce Motion leaves only a fading score.
    private func drawEffects(jellyY: Double) {
        let isShaking = !isCalm && !isRunPaused && freeze <= 0 && timeSinceCrash < Juice.shakeTime
        let shake = isShaking ? Juice.shakeSize * exp(-timeSinceCrash * 8) * world.xScale : 0
        world.position = CGPoint(
            x: origin.x + shake * 0.4 * sin(timeSinceCrash * 71),
            y: origin.y - shake * cos(timeSinceCrash * 58))

        let flash = timeSinceCrash / Juice.impactTime
        impact.isHidden = isCalm || flash >= 1
        impact.alpha = max(0, 1 - flash * flash)
        let impactSize = 62 + 40 * flash
        impact.size = CGSize(width: impactSize, height: impactSize)

        let rise = isCalm ? 0 : 22 * (1 - exp(-timeSincePoint * 5))
        for (label, x) in [(pointLabel, 26.0), (closeLabel, 6)] {
            label.alpha = min(1, max(0, (Juice.popupTime - timeSincePoint) / 0.25))
            // Follows the jelly, but stays below the score.
            label.position = CGPoint(
                x: Config.jellyX + x, y: min(jellyY + 34 + rise, Config.playHeight - 104))
            label.setScale(isCalm ? 1 : 1 + 0.4 * exp(-timeSincePoint * 16))
        }
        scoreLabel.setScale(isCalm ? 1 : 1 + 0.32 * exp(-timeSincePoint * 11))
    }

    #if DEBUG
        /// A simulated player for screenshots. `-autoplay 10` swims until it has 10 points or is paused.
        /// It looks at every step, because looking once a frame made it crash on slow test Macs.
        private var autoplayScore = UserDefaults.standard.integer(forKey: "autoplay")

        private func autoplay() {
            guard game.score < autoplayScore, let rock = game.reef.nextRock else { return }
            let isLow = game.jelly.y + game.jelly.velocity * 0.04 < rock.gapBottom + 27
            if game.phase != .running || (isLow && game.jelly.velocity < 280) { playerInput() }
        }
    #endif

    // MARK: Layout

    private func buildWorld() {
        addChild(world)
        world.addChild(scenery)
        jelly.zPosition = 8
        world.addChild(jelly)
        world.addChild(particles)
        trail.zPosition = 7.5
        world.addChild(trail)
        impact.zPosition = 9.5
        impact.zRotation = 0.2
        world.addChild(impact)

        scoreLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 40)
        targetLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 78)
        placeLabel.position = CGPoint(x: Config.playWidth / 2, y: Config.playHeight - 112)
        for label in labels {
            label.zPosition = 11
            world.addChild(label)
        }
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
        origin = CGPoint(x: layout.originX, y: layout.originY)
        world.position = origin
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
        backgroundColor = Palette.plain(reef).deepSand
        scenery.drawPictures(of: reef, scale: scale)
        jelly.drawPictures(scale: scale)
        particles.drawPictures(scale: scale)
        trail.drawPictures(scale: scale)
        lowerRockPictures = rockPictures("rock-lower", scale: scale)
        upperRockPictures = rockPictures("rock-upper", scale: scale)
        impact.texture = Art.texture("impact", width: 96, height: 96, scale: scale)
        for label in labels { label.sharpness = scale }
    }

    private func rockPictures(_ name: String, scale: Double) -> [SKTexture] {
        (1...Art.rockKinds).map {
            Art.texture(
                "\(name)-\($0)", reef: reef, width: Art.rockWidth, height: Art.rockHeight, scale: scale)
        }
    }

    // MARK: Drawing

    private func draw() {
        // Draw between the last two steps, so motion stays smooth at any frame rate.
        let blend = game.phase == .running ? clock.blend : 1
        let behind = game.reef.speed * Config.timestep * (1 - blend)
        let y = game.previousJellyY + (game.jelly.y - game.previousJellyY) * blend
        if reef != model.reef {
            reef = model.reef
            drawPictures()
        }
        jelly.wear(model.color)
        jelly.show(motion, y: y)
        drawEffects(jellyY: y)
        scenery.update(distance: max(0, distance - behind), time: animationTime, isCalm: isCalm)
        drawRocks(offset: behind)

        // The game-over card shows the score once it appears.
        scoreLabel.isHidden = game.phase == .ready || game.canRestart
        scoreLabel.show("\(game.score)")
        let target = NextTarget.choose(score: game.score, rivals: model.gameCenter.rivals)
        targetLabel.isHidden = game.phase != .running || isRunPaused || target == nil
        targetLabel.show(target?.text ?? "")
        let sign = scenery.sign
        placeLabel.isHidden = game.phase != .running || isRunPaused || sign == nil
        placeLabel.alpha = sign?.alpha ?? 0
        if let sign { placeLabel.show(sign.name) }

        updateScreen()
    }

    private func updateScreen() {
        let screen = currentScreen
        if model.screen != screen { model.screen = screen }
    }

    private func drawRocks(offset: Double) {
        guard !lowerRockPictures.isEmpty, !upperRockPictures.isEmpty else { return }
        while rockNodes.count < game.reef.rocks.count { addRockNodes() }

        for (index, nodes) in rockNodes.enumerated() {
            let isUsed = index < game.reef.rocks.count
            nodes.lower.isHidden = !isUsed
            nodes.upper.isHidden = !isUsed
            guard isUsed else { continue }

            let rock = game.reef.rocks[index]
            let center = rock.left + Config.rockWidth / 2 + offset
            let kind = rock.number % Art.rockKinds
            nodes.lower.texture = lowerRockPictures[kind]
            nodes.lower.position = CGPoint(x: center, y: rock.gapBottom + Art.rockPad)
            nodes.upper.texture = upperRockPictures[kind]
            nodes.upper.position = CGPoint(x: center, y: rock.gapTop - Art.rockPad)
        }
    }

    private func addRockNodes() {
        let size = CGSize(width: Art.rockWidth, height: Art.rockHeight)
        let lower = SKSpriteNode(color: .clear, size: size)
        let upper = SKSpriteNode(color: .clear, size: size)
        // Placed by the edge of the opening.
        lower.anchorPoint = CGPoint(x: 0.5, y: 1)
        upper.anchorPoint = CGPoint(x: 0.5, y: 0)
        for node in [lower, upper] {
            node.zPosition = 5
            world.addChild(node)
        }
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
