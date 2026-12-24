/// Another player on the leaderboard.
public struct Rival: Equatable, Sendable {
    public let name: String
    public let score: Int

    public init(name: String, score: Int) {
        self.name = name
        self.score = score
    }
}

/// What to aim for next: a real player if there is one to chase, otherwise the next rank.
public enum NextTarget: Equatable, Sendable {
    case player(Rival)
    case rank(Rank)

    public static func choose(score: Int, rivals: [Rival]) -> NextTarget? {
        // A tie still counts as something to beat.
        let ahead = rivals.filter { $0.score > 0 && $0.score >= score }
        if let closest = ahead.min(by: { $0.score < $1.score }) { return .player(closest) }
        return Rank.next(after: score).map { .rank($0) }
    }

    /// The score to reach.
    public var score: Int {
        switch self {
        case .player(let rival): rival.score
        case .rank(let rank): rank.score
        }
    }

    /// For example "Ana at 32".
    public var text: String {
        switch self {
        case .player(let rival):
            let isLong = rival.name.count > 14
            let name = isLong ? String(rival.name.prefix(13)) + "…" : rival.name
            return "\(name) at \(rival.score)"
        case .rank(let rank):
            return "\(rank.name) at \(rank.score)"
        }
    }
}
