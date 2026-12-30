/// Titles earned by the best score. Each unlocks a jelly color.
public enum Rank: Int, CaseIterable, Sendable {
    case drifter, ripple, current, tide, undertow, moon, tempest, leviathan, eclipse

    public var name: String {
        switch self {
        case .drifter: "Drifter"
        case .ripple: "Ripple"
        case .current: "Current"
        case .tide: "Tide"
        case .undertow: "Undertow"
        case .moon: "Moon"
        case .tempest: "Tempest"
        case .leviathan: "Leviathan"
        case .eclipse: "Eclipse"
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
