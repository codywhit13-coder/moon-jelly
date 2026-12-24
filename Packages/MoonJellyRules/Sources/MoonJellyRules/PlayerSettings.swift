import Foundation

/// The player's choices, saved on this device.
public struct PlayerSettings {
    private static let soundKey = "isSoundOn"
    private static let vibrationKey = "isVibrationOn"
    private static let colorKey = "jellyColor"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isSoundOn: Bool {
        get { isOn(Self.soundKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.soundKey) }
    }

    public var isVibrationOn: Bool {
        get { isOn(Self.vibrationKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.vibrationKey) }
    }

    /// The chosen color, or the newest unlocked one if the player has not chosen another.
    public func color(best: Int) -> JellyColor {
        let chosen = defaults.string(forKey: Self.colorKey).flatMap(JellyColor.init)
        if let chosen, isUnlocked(chosen, best: best) { return chosen }
        return Rank.earned(by: best).color
    }

    /// Choosing the newest color keeps following new ranks. Locked colors are ignored.
    public func choose(_ color: JellyColor, best: Int) {
        guard isUnlocked(color, best: best) else { return }
        if color == Rank.earned(by: best).color {
            defaults.removeObject(forKey: Self.colorKey)
        } else {
            defaults.set(color.rawValue, forKey: Self.colorKey)
        }
    }

    private func isUnlocked(_ color: JellyColor, best: Int) -> Bool {
        Rank.allCases.contains { $0.color == color && $0.isEarned(by: best) }
    }

    /// Everything is on until the player turns it off.
    private func isOn(_ key: String) -> Bool {
        defaults.object(forKey: key) == nil || defaults.bool(forKey: key)
    }
}
