import Foundation

/// What the contest needs to remember on this device, so runs made offline can still count.
public struct ContestNotebook {
    public struct Start: Equatable, Sendable {
        public let week: String
        public let number: Int
        public let seed: UInt64
    }

    private struct Saved: Codable {
        let page: ContestPage
        /// How far this device's clock is behind the server's, in seconds.
        let clockError: Double
    }

    private struct LastRun: Codable {
        let week: String
        let number: Int
    }

    private static let pageKey = "contestPage"
    private static let lastRunKey = "contestLastRun"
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

    /// Takes the next run number and its reef. Returns nil if this week's reefs are not known yet.
    /// A number is used up when a run starts, so a reef cannot be tried again.
    public func startRun(at date: Date) -> Start? {
        guard let page, let me = page.me, !me.isBanned, let seed = UInt64(page.week.seed, radix: 16) else { return nil }
        let now = serverTime(at: date)
        guard now >= page.date(page.week.startsAt), now < page.date(page.week.endsAt) else { return nil }
        let last = read(LastRun.self, Self.lastRunKey)
        let used = last?.week == page.week.id ? last?.number ?? 0 : 0
        let number = max(used, me.lastRun) + 1
        write(LastRun(week: page.week.id, number: number), Self.lastRunKey)
        return Start(week: page.week.id, number: number, seed: ContestRun.seed(week: seed, number: number))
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
        for key in [Self.pageKey, Self.lastRunKey, Self.waitingKey] { defaults.removeObject(forKey: key) }
    }

    private func read<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func write(_ value: some Encodable, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
