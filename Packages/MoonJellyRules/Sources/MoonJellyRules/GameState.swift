/// The complete rules of a run. It knows nothing about drawing, input or frame rate.
public struct GameState: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case ready, running, over
    }

    public private(set) var phase = Phase.ready
    public private(set) var jellyY = GameState.startY
    /// Jelly height one step earlier, used to draw smoothly between steps.
    public private(set) var previousJellyY = GameState.startY
    /// Upward speed. Negative while falling.
    public private(set) var jellyVelocity = 0.0
    public private(set) var rocks: [Rock] = []
    public private(set) var speed = Config.startSpeed

    private var stepsSinceCrash = 0
    private var random: SeededRandom

    /// Halfway between the sea floor and the top of the play area.
    public static let startY = (Config.floorHeight + Config.playHeight) / 2

    public init(seed: UInt64) {
        self.init(random: SeededRandom(seed: seed))
    }

    private init(random: SeededRandom) {
        self.random = random
        addRocks()
    }

    public static func == (a: GameState, b: GameState) -> Bool {
        a.phase == b.phase && a.jellyY == b.jellyY && a.jellyVelocity == b.jellyVelocity
            && a.rocks == b.rocks
    }

    /// True once a tap will start a new run after a crash.
    public var canRestart: Bool {
        phase == .over && Double(stepsSinceCrash) * Config.timestep >= Config.restartDelay
    }

    /// The only thing a player can do. It also starts the first run and restarts after a crash.
    public mutating func pulse() {
        if phase == .over {
            guard canRestart else { return }
            self = GameState(random: random)
        }
        phase = .running
        jellyVelocity = Config.pulseSpeed
    }

    /// Advances the game by exactly one fixed timestep.
    public mutating func step() {
        switch phase {
        case .ready:
            return
        case .over:
            stepsSinceCrash += 1
        case .running:
            moveJelly()
            moveRocks()
            if touchesSomething { crash() }
        }
    }

    private mutating func moveJelly() {
        let oldVelocity = jellyVelocity
        jellyVelocity = max(oldVelocity - Config.gravity * Config.timestep, -Config.maxFallSpeed)
        previousJellyY = jellyY
        jellyY += (oldVelocity + jellyVelocity) / 2 * Config.timestep

        let highest = Config.playHeight - Config.jellyRadius
        if jellyY > highest {
            jellyY = highest
            jellyVelocity = min(jellyVelocity, 0)
        }
    }

    private mutating func moveRocks() {
        for index in rocks.indices {
            rocks[index].left -= speed * Config.timestep
        }
        rocks.removeAll { $0.right <= 0 }
        addRocks()
    }

    private mutating func addRocks() {
        while rocks.last.map({ $0.left < Config.playWidth }) ?? true {
            let left = rocks.last.map { $0.left + Config.rockSpacing } ?? Config.firstRockX
            let previousCenter = rocks.last?.gapCenter ?? GameState.startY
            rocks.append(makeRock(left: left, after: previousCenter))
        }
    }

    private mutating func makeRock(left: Double, after previousCenter: Double) -> Rock {
        let height = Config.startGapHeight
        let margin = Config.minRockLength + height / 2
        let lowest = max(Config.floorHeight + margin, previousCenter - Config.maxGapShift)
        let highest = min(Config.playHeight - margin, previousCenter + Config.maxGapShift)
        let center = Double.random(in: lowest...highest, using: &random)
        return Rock(left: left, gapCenter: center, gapHeight: height)
    }

    private var touchesSomething: Bool {
        let radius = Config.jellyRadius
        return jellyY - radius <= Config.floorHeight
            || rocks.contains { $0.hits(x: Config.jellyX, y: jellyY, radius: radius) }
    }

    private mutating func crash() {
        phase = .over
        previousJellyY = jellyY
        stepsSinceCrash = 0
    }
}
