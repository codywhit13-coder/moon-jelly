import Foundation

/// Something that happened during a step, for score labels, sounds and haptics.
public enum GameEvent: Equatable, Sendable {
    case point, closeShave, crash
}

/// The complete rules of a run. It knows nothing about drawing, input or frame rate.
public struct GameState: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case ready, running, over
    }

    public private(set) var phase = Phase.ready
    public private(set) var jelly = Jelly()
    /// Jelly height one step earlier, used to draw smoothly between steps.
    public private(set) var previousJellyY = Jelly.startY
    public private(set) var reef: Reef
    public private(set) var score = 0
    /// How long this run has lasted, in timesteps.
    public private(set) var stepsPlayed = 0
    /// Decides where every rock is.
    public let seed: UInt64
    /// The timestep of every tap. With the seed, this is enough to play the run again.
    public private(set) var taps: [Int] = []

    /// Smallest space so far between the jelly and the column it is passing.
    private var closestClearance = Double.infinity
    private var stepsSinceCrash = 0

    public init(seed: UInt64) {
        self.seed = seed
        reef = Reef(seed: seed)
    }

    /// True if a tap now would start a new run.
    public var isWaitingToStart: Bool { phase == .ready || canRestart }

    /// True once a tap will start a new run after a crash.
    public var canRestart: Bool {
        phase == .over && Double(stepsSinceCrash) * Config.timestep >= Config.restartDelay
    }

    /// This run in the form that is saved and sent to the leaderboards.
    public func result(date: Date) -> RunResult {
        RunResult(
            score: score, gapsPassed: reef.gapsPassed,
            duration: Double(stepsPlayed) * Config.timestep, date: date)
    }

    /// The only thing a player can do. It also starts the first run and restarts after a crash.
    /// Returns false for a tap that comes too soon after a crash.
    /// `newSeed` chooses the rocks if this tap starts a run. Otherwise it is ignored.
    @discardableResult
    public mutating func pulse(newSeed: UInt64? = nil) -> Bool {
        if phase == .over {
            guard canRestart else { return false }
            self = GameState(seed: newSeed ?? seed &+ 1)
        } else if phase == .ready, let newSeed {
            self = GameState(seed: newSeed)
        }
        phase = .running
        jelly.pulse()
        // Two taps in one timestep do the same as one.
        if taps.last != stepsPlayed { taps.append(stepsPlayed) }
        return true
    }

    /// Leaves this run. The next one waits for a tap, with new rocks.
    public mutating func returnToStart() {
        self = GameState(seed: seed &+ 1)
    }

    /// Advances the game by exactly one fixed timestep.
    @discardableResult
    public mutating func step() -> GameEvent? {
        switch phase {
        case .ready:
            return nil
        case .over:
            stepsSinceCrash += 1
            return nil
        case .running:
            return swim()
        }
    }

    private mutating func swim() -> GameEvent? {
        stepsPlayed += 1
        let gapsBefore = reef.gapsPassed
        previousJellyY = jelly.y
        jelly.step()
        reef.step()

        if jelly.touchesFloor || reef.hits(y: jelly.y, radius: Config.jellyRadius) {
            phase = .over
            previousJellyY = jelly.y
            return .crash
        }
        if reef.gapsPassed > gapsBefore {
            let isClose = closestClearance <= Config.closeDistance
            closestClearance = .infinity
            score += isClose ? Config.closeGapPoints : Config.gapPoints
            return isClose ? .closeShave : .point
        }
        if let rock = reef.nextRock {
            let clearance = rock.clearance(
                x: Config.jellyX, y: jelly.y, radius: Config.jellyRadius)
            closestClearance = min(closestClearance, clearance)
        }
        return nil
    }
}
