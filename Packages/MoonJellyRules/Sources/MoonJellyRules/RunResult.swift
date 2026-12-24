import Foundation

/// A finished run, with enough detail to tell whether its score is possible.
public struct RunResult: Codable, Equatable, Sendable {
    public let score: Int
    public let gapsPassed: Int
    /// Seconds of play, without pauses.
    public let duration: Double
    public let date: Date

    public init(score: Int, gapsPassed: Int, duration: Double, date: Date) {
        self.score = score
        self.gapsPassed = gapsPassed
        self.duration = duration
        self.date = date
    }

    /// False if the rules could never produce this score in this time.
    public var isPossible: Bool {
        guard gapsPassed >= 0, duration.isFinite, duration >= 0 else { return false }
        // Every gap takes over a second. This also keeps the sums below small.
        guard Double(gapsPassed) <= duration else { return false }
        let lowest = gapsPassed * Config.gapPoints
        let highest = gapsPassed * Config.closeGapPoints
        guard (lowest...highest).contains(score) else { return false }
        // A little slack for whole timesteps.
        return duration >= Self.fastestTime(forGaps: gapsPassed) * 0.99 - 0.1
    }

    /// Rocks move at a set speed, so passing a number of gaps always takes the same time.
    static func fastestTime(forGaps gaps: Int) -> Double {
        let backOfJelly = Config.jellyX - Config.jellyRadius
        return (0..<gaps).reduce(0.0) { time, passed in
            let distance =
                passed == 0
                ? Config.firstRockX + Config.rockWidth - backOfJelly : Config.rockSpacing
            return time + distance / Difficulty.speed(gapsPassed: passed)
        }
    }
}
