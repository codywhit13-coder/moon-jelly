/// A reef the contest server has given to this player for one run.
public struct OpenRun: Codable, Equatable, Sendable {
    /// The Monday the week began, such as "2027-01-04".
    public let week: String
    /// 16 hex digits that decide where every rock is.
    let seed: String
    /// Shows the server that it gave this reef to this player, and when.
    public let ticket: String
    /// The run only counts if it starts before this time on the server's clock, in milliseconds.
    let startBy: Double

    /// The seed for the game's rules.
    public var reef: UInt64? { UInt64(seed, radix: 16) }
}

/// A recording of one contest run. The contest server plays it again to find the score itself.
public struct ContestRun: Codable, Equatable, Sendable {
    public let week: String
    public let seed: String
    public let ticket: String
    public let taps: [Int]
    /// How long the run lasted, in timesteps.
    public let steps: Int
    /// What this device counted. The server must reach the same numbers.
    public let score: Int
    public let gaps: Int

    public init(week: String, ticket: String, game: GameState) {
        self.week = week
        self.ticket = ticket
        let digits = String(game.seed, radix: 16)
        seed = String(repeating: "0", count: 16 - digits.count) + digits
        taps = game.taps
        steps = game.stepsPlayed
        score = game.score
        gaps = game.reef.gapsPassed
    }
}
