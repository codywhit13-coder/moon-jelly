import Foundation

/// Keeps the best score on this device.
public struct BestScoreStore {
    private static let key = "bestScore"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var best: Int { defaults.integer(forKey: Self.key) }

    /// Saves the score if it beats the best one. Returns true for a new best.
    public func record(_ score: Int) -> Bool {
        guard score > best else { return false }
        defaults.set(score, forKey: Self.key)
        return true
    }
}
