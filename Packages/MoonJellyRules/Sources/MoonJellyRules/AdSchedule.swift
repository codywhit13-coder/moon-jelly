import Foundation

/// Decides when a full-screen ad may appear between runs. Saved on this device.
public struct AdSchedule {
    private static let runsKey = "finishedRuns"
    private static let runsSinceAdKey = "runsSinceAd"
    private static let firstOpenedKey = "firstOpened"
    private static let lastAdKey = "lastAd"
    private let defaults: UserDefaults

    /// `now` is saved as the start of the first session, the first time the game is opened.
    public init(defaults: UserDefaults = .standard, now: Date = .now) {
        self.defaults = defaults
        if defaults.object(forKey: Self.firstOpenedKey) == nil {
            defaults.set(now.timeIntervalSince1970, forKey: Self.firstOpenedKey)
        }
    }

    public func finishRun() {
        for key in [Self.runsKey, Self.runsSinceAdKey] {
            defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
        }
    }

    public func canShowAd(at now: Date) -> Bool {
        defaults.integer(forKey: Self.runsKey) > Config.adFreeRuns
            && defaults.integer(forKey: Self.runsSinceAdKey) >= Config.runsBetweenAds
            && hasPassed(Config.adFreeTime, since: Self.firstOpenedKey, at: now)
            && hasPassed(Config.secondsBetweenAds, since: Self.lastAdKey, at: now)
    }

    public func showedAd(at now: Date) {
        defaults.set(0, forKey: Self.runsSinceAdKey)
        defaults.set(now.timeIntervalSince1970, forKey: Self.lastAdKey)
    }

    /// A clock that was turned back counts as passed, so a wrong date never lasts.
    private func hasPassed(_ seconds: Double, since key: String, at now: Date) -> Bool {
        guard defaults.object(forKey: key) != nil else { return true }
        let passed = now.timeIntervalSince1970 - defaults.double(forKey: key)
        return passed >= seconds || passed < 0
    }
}
