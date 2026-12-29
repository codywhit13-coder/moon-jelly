/// SplitMix64. The same seed always gives the same reef, which makes runs repeatable in tests.
public struct SeededRandom: RandomNumberGenerator, Equatable, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A number from 0 up to, but not including, 1. The contest server makes exactly the same ones,
    /// so this does not use Swift's own ranges, which could change.
    public mutating func unit() -> Double {
        Double(next() >> 11) * 0x1p-53
    }
}
