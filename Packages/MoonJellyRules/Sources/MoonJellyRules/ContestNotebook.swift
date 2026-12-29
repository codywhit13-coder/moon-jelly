import Foundation

/// What the contest needs to remember on this device, so runs that could not be sent at once can still count.
public struct ContestNotebook {
    private struct Saved: Codable {
        let page: ContestPage
        /// How far this device's clock is behind the server's, in seconds.
        let clockError: Double
    }

    private static let pageKey = "contestPage"
    private static let waitingKey = "contestWaitingRuns"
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
    public func canStart(_ run: OpenRun, at date: Date) -> Bool { secondsLeft(for: run, at: date) > 0 }

    /// False once a newer reef should replace this one. At the end of a week, there is no better one yet.
    public func isFresh(_ run: OpenRun, at date: Date) -> Bool {
        let left = secondsLeft(for: run, at: date)
        return left > 120 || left > 0 && run.startBy == page?.week.endsAt
    }

    private func secondsLeft(for run: OpenRun, at date: Date) -> TimeInterval {
        Date(timeIntervalSince1970: run.startBy / 1000).timeIntervalSince(serverTime(at: date))
    }

    /// True if the newest page is about a week that has ended.
    public func isPageOld(at date: Date) -> Bool {
        page.map { serverTime(at: date) >= $0.date($0.week.endsAt) } ?? true
    }

    /// Runs that the server has not seen yet, best first. Equal scores keep their order.
    public var waiting: [ContestRun] { read([ContestRun].self, Self.waitingKey) ?? [] }

    /// Keeps a few, because the best one can still arrive too late.
    public func add(_ run: ContestRun) {
        guard run.score > 0 else { return }
        if let page, page.week.id == run.week, let score = page.me?.score, score >= run.score { return }
        var runs = waiting
        runs.insert(run, at: runs.firstIndex { $0.score < run.score } ?? runs.endIndex)
        write(Array(runs.prefix(5)), Self.waitingKey)
    }

    /// The server does not want this run.
    public func remove(_ run: ContestRun) {
        write(waiting.filter { $0 != run }, Self.waitingKey)
    }

    /// The server has saved this run, so only better ones from its week still matter.
    public func markSent(_ run: ContestRun) {
        write(waiting.filter { $0.week != run.week || $0.score > run.score }, Self.waitingKey)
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
