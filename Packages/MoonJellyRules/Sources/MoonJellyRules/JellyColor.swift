/// What the jelly can wear. This never affects the rules.
public enum JellyColor: String, CaseIterable, Sendable {
    case turquoise, blue, lime, violet, pink, pearl
    // Premium skins that move. These are earned with a score.
    case tempest, leviathan, eclipse
    // These will be sold.
    case midnight, dragonfire, koi, kintsugi, aurora

    public var name: String {
        switch self {
        case .midnight: "Midnight Zone"
        case .koi: "Koi Pond"
        case .aurora: "Northern Lights"
        default: rawValue.capitalized
        }
    }

    /// The rank that unlocks it. Nil if it is for sale.
    public var rank: Rank? { Rank.allCases.first { $0.color == self } }
    public var isForSale: Bool { rank == nil }
    public var isPremium: Bool { isForSale || rank.map { $0.rawValue > Rank.moon.rawValue } == true }
}

/// Whether the skins that will be sold can be worn.
public enum PaidSkins: String, Sendable {
    /// Nobody sees them.
    case off
    /// Everyone can wear them, to try them out before there is a shop.
    case test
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
        case .tempest: .tempest
        case .leviathan: .leviathan
        case .eclipse: .eclipse
        }
    }

    public func isEarned(by best: Int) -> Bool { score <= best }
}
