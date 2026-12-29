/// A recording of one contest run. The contest server plays it again to find the score itself.
public struct ContestRun: Codable, Equatable, Sendable {
    /// The Monday the week began, such as "2027-01-04".
    public let week: String
    /// 1 for the player's first run of the week.
    public let number: Int
    public let taps: [Int]
    /// How long the run lasted, in timesteps.
    public let steps: Int
    /// What this device counted. The server must reach the same numbers.
    public let score: Int
    public let gaps: Int

    public init(week: String, number: Int, game: GameState) {
        self.week = week
        self.number = number
        taps = game.taps
        steps = game.stepsPlayed
        score = game.score
        gaps = game.reef.gapsPassed
    }

    /// Everyone's first run of a week has the same reef, everyone's second run has the same one, and so on.
    public static func seed(week: UInt64, number: Int) -> UInt64 {
        var random = SeededRandom(seed: week ^ UInt64(number))
        return random.next()
    }
}
