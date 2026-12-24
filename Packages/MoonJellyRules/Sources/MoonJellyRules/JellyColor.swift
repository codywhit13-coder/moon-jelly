/// What the jelly can wear. This never affects the rules.
public enum JellyColor: String, CaseIterable, Sendable {
    case turquoise, blue, lime, violet, pink, pearl

    public var name: String { rawValue.capitalized }
}

extension Rank {
    /// The color this rank unlocks.
    public var color: JellyColor {
        switch self {
        case .drifter: .turquoise
        case .ripple: .blue
        case .current: .lime
        case .tide: .violet
        case .undertow: .pink
        case .moon: .pearl
        }
    }

    public func isEarned(by best: Int) -> Bool { score <= best }
}
