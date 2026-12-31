import Foundation

/// The player's choices, saved on this device.
public struct PlayerSettings {
    private static let soundKey = "isSoundOn"
    private static let vibrationKey = "isVibrationOn"
    private static let colorKey = "jellyColor"
    private static let trialKey = "colorTrial"
    private static let trialEndKey = "colorTrialEnd"
    private static let ownedSkinsKey = "ownedSkins"
    private static let reefKey = "reefStyle"
    private static let ownedReefsKey = "ownedReefStyles"
    private let defaults: UserDefaults
    private let paidSkins: PaidSkins

    public init(defaults: UserDefaults = .standard, paidSkins: PaidSkins = .off) {
        self.defaults = defaults
        self.paidSkins = paidSkins
    }

    public var isSoundOn: Bool {
        get { isOn(Self.soundKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.soundKey) }
    }

    public var isVibrationOn: Bool {
        get { isOn(Self.vibrationKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.vibrationKey) }
    }

    // MARK: Jelly colors

    /// The chosen color, or the newest earned one if the player has not chosen another.
    public func color(best: Int, at now: Date = .now) -> JellyColor {
        let chosen = defaults.string(forKey: Self.colorKey).flatMap(JellyColor.init(rawValue:))
        if let chosen, isUnlocked(chosen, best: best, at: now) { return chosen }
        return Rank.earned(by: best).color
    }

    /// Choosing the newest color keeps following new ranks. Locked colors are ignored.
    public func choose(_ color: JellyColor, best: Int, at now: Date = .now) {
        guard isUnlocked(color, best: best, at: now) else { return }
        if color == Rank.earned(by: best).color {
            defaults.removeObject(forKey: Self.colorKey)
        } else {
            defaults.set(color.rawValue, forKey: Self.colorKey)
        }
    }

    public func isUnlocked(_ color: JellyColor, best: Int, at now: Date = .now) -> Bool {
        guard let rank = color.rank else {
            return switch paidSkins {
            case .off: false
            case .test: true
            case .shop: ownedSkins.contains(color)
            }
        }
        return rank.isEarned(by: best) || trialEnd(of: color, at: now) != nil
    }

    /// The skins that were bought. Saved here so that they can be worn at once, and without internet.
    public var ownedSkins: Set<JellyColor> {
        get {
            let saved = defaults.stringArray(forKey: Self.ownedSkinsKey) ?? []
            return Set(saved.compactMap(JellyColor.init(rawValue:)).filter(\.isForSale))
        }
        nonmutating set { defaults.set(newValue.map(\.rawValue).sorted(), forKey: Self.ownedSkinsKey) }
    }

    /// Lends a color for a day. Only one color can be tried at a time, and premium skins are never lent.
    public func startTrial(of color: JellyColor, at now: Date = .now) {
        guard !color.isPremium else { return }
        defaults.set(color.rawValue, forKey: Self.trialKey)
        defaults.set(now.timeIntervalSince1970 + Config.colorTrialTime, forKey: Self.trialEndKey)
    }

    /// Nil if the color is not being tried.
    public func trialEnd(of color: JellyColor, at now: Date = .now) -> Date? {
        guard defaults.string(forKey: Self.trialKey) == color.rawValue else { return nil }
        let end = Date(timeIntervalSince1970: defaults.double(forKey: Self.trialEndKey))
        // Turning the clock back does not make a trial longer.
        let left = end.timeIntervalSince(now)
        return left > 0 && left <= Config.colorTrialTime ? end : nil
    }

    // MARK: Reef styles

    public var reef: ReefStyle {
        let chosen = defaults.string(forKey: Self.reefKey).flatMap(ReefStyle.init)
        return chosen.flatMap { isUnlocked($0) ? $0 : nil } ?? .sunset
    }

    /// Locked styles are ignored.
    public func choose(_ reef: ReefStyle) {
        guard isUnlocked(reef) else { return }
        defaults.set(reef.rawValue, forKey: Self.reefKey)
    }

    public func isUnlocked(_ reef: ReefStyle) -> Bool {
        reef == .sunset || ownedReefs.contains(reef.rawValue)
    }

    /// Unlocked styles are kept.
    public func unlock(_ reef: ReefStyle) {
        guard !isUnlocked(reef) else { return }
        defaults.set(ownedReefs + [reef.rawValue], forKey: Self.ownedReefsKey)
    }

    private var ownedReefs: [String] { defaults.stringArray(forKey: Self.ownedReefsKey) ?? [] }

    /// Everything is on until the player turns it off.
    private func isOn(_ key: String) -> Bool {
        defaults.object(forKey: key) == nil || defaults.bool(forKey: key)
    }
}
