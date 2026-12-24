/// The moving rock columns. Nothing the jelly does changes them, so a seed always gives the same reef.
public struct Reef: Equatable, Sendable {
    public private(set) var rocks: [Rock] = []
    private var time = 0.0
    private var random: SeededRandom

    public init(seed: UInt64) {
        self.init(random: SeededRandom(seed: seed))
    }

    private init(random: SeededRandom) {
        self.random = random
        addRocks()
    }

    /// A different reef for the next run.
    public func next() -> Reef {
        Reef(random: random)
    }

    /// The first column the jelly has not fully cleared.
    public var nextRock: Rock? {
        rocks.first { $0.right > Config.jellyX - Config.jellyRadius }
    }

    public var gapsPassed: Int { nextRock?.number ?? 0 }
    public var speed: Double { Difficulty.speed(gapsPassed: gapsPassed) }

    /// Moves everything by one timestep.
    public mutating func step() {
        let distance = speed * Config.timestep
        time += Config.timestep
        for index in rocks.indices {
            rocks[index].left -= distance
            rocks[index].moveOpening(time: time)
        }
        rocks.removeAll { $0.right <= 0 }
        addRocks()
    }

    public func hits(y: Double, radius: Double) -> Bool {
        nextRock?.hits(x: Config.jellyX, y: y, radius: radius) ?? false
    }

    private mutating func addRocks() {
        while rocks.last.map({ $0.left < Config.playWidth }) ?? true {
            var rock = makeRock(after: rocks.last)
            rock.moveOpening(time: time)
            rocks.append(rock)
        }
    }

    private mutating func makeRock(after previous: Rock?) -> Rock {
        let number = previous.map { $0.number + 1 } ?? 0
        let height = Difficulty.gapHeight(forGap: number)
        let drift = Difficulty.drift(forGap: number)

        // Leave room for both openings to drift apart, so they are never further away than allowed.
        let maxShift = Config.maxGapShift - drift - (previous?.drift ?? 0)
        let previousCenter = previous?.restingCenter ?? Jelly.startY
        let margin = Config.minRockLength + height / 2 + drift
        let lowest = max(Config.floorHeight + margin, previousCenter - maxShift)
        let highest = min(Config.playHeight - margin, previousCenter + maxShift)

        return Rock(
            number: number,
            left: previous.map { $0.left + Config.rockSpacing } ?? Config.firstRockX,
            center: Double.random(in: lowest...highest, using: &random),
            gapHeight: height,
            drift: drift,
            driftPhase: Double.random(in: 0..<(2 * .pi), using: &random)
        )
    }
}
