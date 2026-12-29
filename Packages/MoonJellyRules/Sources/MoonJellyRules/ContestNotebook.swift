import Foundation

/// What the contest needs to remember on this device, so a run that could not be sent at once can still count.
public struct ContestNotebook {
    private struct Saved: Codable {
        let page: ContestPage
        /// How far this device's clock is behind the server's, in seconds.
        let clockError: Double
    }

    private static let pageKey = "contestPage"
    private static let waitingKey = "contestWaitingRun"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The newest answer from the server.
    public var page: ContestPage? { read(Saved.self, Self.pageKey)?.page }

    public func save(_ page: ContestPage, receivedAt date: Date) {
        let serverTime = page.date(page.now)
        write(Saved(page: page, clockError: serverTime.timeIntervalSince(date)), Self.pageKey)
    }

    /// The server's time, which decides when a week ends.
    public func serverTime(at date: Date) -> Date {
        date.addingTimeInterval(read(Saved.self, Self.pageKey)?.clockError ?? 0)
    }

    /// True while a run in this reef can still start in time to count.
    public func canStart(_ run: OpenRun, at date: Date, sparing seconds: Double = 0) -> Bool {
        serverTime(at: date).addingTimeInterval(seconds) < Date(timeIntervalSince1970: run.startBy / 1000)
    }

    /// True if the newest page is about a week that has ended.
    public func isPageOld(at date: Date) -> Bool {
        page.map { serverTime(at: date) >= $0.date($0.week.endsAt) } ?? true
    }

    /// The best run that the server has not seen yet.
    public var waiting: ContestRun? { read(ContestRun.self, Self.waitingKey) }

    /// Only the best run of a week matters. An equal score keeps the earlier run.
    public func add(_ run: ContestRun) {
        guard run.score > 0 else { return }
        if let waiting, waiting.week == run.week, waiting.score >= run.score { return }
        if let page, page.week.id == run.week, let score = page.me?.score, score >= run.score { return }
        write(run, Self.waitingKey)
    }

    /// A better run may have replaced it while it was being sent. That one stays.
    public func remove(_ run: ContestRun) {
        if waiting == run { defaults.removeObject(forKey: Self.waitingKey) }
    }

    public func erase() {
        for key in [Self.pageKey, Self.waitingKey] { defaults.removeObject(forKey: key) }
    }

    private func read<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func write(_ value: some Encodable, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
