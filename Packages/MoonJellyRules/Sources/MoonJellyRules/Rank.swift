/// Titles earned by the best score. Each will unlock a jelly color.
public enum Rank: Int, CaseIterable, Sendable {
    case drifter, ripple, current, tide, undertow, moon

    public var name: String {
        switch self {
        case .drifter: "Drifter"
        case .ripple: "Ripple"
        case .current: "Current"
        case .tide: "Tide"
        case .undertow: "Undertow"
        case .moon: "Moon"
        }
    }

    /// The score that earns this rank.
    public var score: Int { Config.rankScores[rawValue] }

    public static func earned(by score: Int) -> Rank {
        allCases.last { $0.score <= score } ?? .drifter
    }

    /// Nil once every rank is earned.
    public static func next(after score: Int) -> Rank? {
        allCases.first { $0.score > score }
    }
}
