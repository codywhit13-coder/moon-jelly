import Foundation

/// Runs waiting to be sent to the leaderboards. They are saved on the device, so offline scores are not lost.
public struct ScoreOutbox {
    private static let key = "unsentRuns"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Oldest first. Impossible runs are never returned, even if the saved data was changed.
    public var runs: [RunResult] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        let saved = (try? JSONDecoder().decode([RunResult].self, from: data)) ?? []
        return saved.filter(\.isPossible)
    }

    public func add(_ run: RunResult) {
        guard run.score > 0, run.isPossible else { return }
        // An older run only matters while it beats every newer one.
        save(runs.filter { $0.score > run.score } + [run])
    }

    public func remove(_ sent: [RunResult]) {
        save(runs.filter { !sent.contains($0) })
    }

    private func save(_ runs: [RunResult]) {
        defaults.set(try? JSONEncoder().encode(runs), forKey: Self.key)
    }
}

extension [RunResult] {
    /// The best run on or after a date. Weekly boards must not get a score from an earlier week.
    public func best(since start: Date = .distantPast) -> RunResult? {
        filter { $0.date >= start }.max { $0.score < $1.score }
    }
}
