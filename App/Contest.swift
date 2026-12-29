import Foundation
import MoonJellyRules
import Observation

/// The weekly contest: who is playing, this week's scores, and runs that still have to be sent.
/// The game never waits for any of this.
@MainActor
@Observable
final class Contest {
    private static let tokenName = "contestToken"

    private(set) var page: ContestPage?
    /// Why the newest scores could not be loaded.
    private(set) var problem: ContestProblem?
    private var token: String?

    private let server: ContestServer?
    private let notebook = ContestNotebook()
    /// Used until the server has answered once.
    private let plannedSchedule = ContestSchedule(day: Setting.launch)
    /// Why the last run did not count, if it was meant for the contest.
    private(set) var lastRunNote: String?
    /// True when the player has entered, but the next run cannot count because the server is out of reach.
    private(set) var isNextRunMissing = false
    /// The reef for the next run. It is asked for early, so the game never waits for it.
    @ObservationIgnored private var nextRun: OpenRun?
    @ObservationIgnored private var currentRun: OpenRun?
    @ObservationIgnored private var lastRun: ContestRun?
    @ObservationIgnored private var isPreparing = false
    @ObservationIgnored private var refreshing: Task<Void, Never>?
    @ObservationIgnored private var needsRefresh = false

    /// From `Support/Contest.xcconfig`.
    private enum Setting {
        static let launch = text("ContestLaunch")
        static let prize = "$" + text("ContestPrizeDollars")
        static let server = text("ContestServer")

        private static func text(_ key: String) -> String {
            Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
        }
    }

    init() {
        #if DEBUG
            if SampleContest.isOn {
                server = nil
                page = SampleContest.page(nickname: SampleContest.isEntered ? "Coral Comet 27" : nil)
                return
            }
        #endif
        server = Setting.server.isEmpty ? nil : URL(string: "https://\(Setting.server)").map(ContestServer.init)
        guard server != nil else { return }
        page = notebook.page
        token = Keychain.read(Self.tokenName)
    }

    /// False until the game has a contest server.
    var isConnected: Bool {
        #if DEBUG
            if SampleContest.isOn { return true }
        #endif
        return server != nil
    }

    var me: ContestPage.Me? { page?.me }
    var prize: String { page?.prize ?? Setting.prize }
    var schedule: ContestSchedule? { page?.schedule ?? plannedSchedule }

    /// Nil when it is not known whether the contest is running, so the app never says so by mistake.
    func phase(at date: Date) -> ContestSchedule.Phase? {
        let phase = schedule?.phase(at: serverTime(at: date))
        if case .live? = phase, page == nil { return nil }
        return phase
    }

    func serverTime(at date: Date) -> Date { notebook.serverTime(at: date) }

    // MARK: Runs

    /// Returns the seed of the contest's next reef, or nil if this run cannot count for the contest.
    func startRun() -> UInt64? {
        guard isPlaying else {
            currentRun = nil
            return nil
        }
        currentRun = nextRun.flatMap { notebook.canStart($0, at: .now) ? $0 : nil }
        nextRun = nil
        Task { await prepareRun() }
        return currentRun?.reef
    }

    func finishRun(_ game: GameState) {
        lastRunNote = nil
        guard isPlaying else { return }
        guard let currentRun, currentRun.reef == game.seed else {
            lastRunNote = "No internet, so this run didn't count for the contest"
            return
        }
        self.currentRun = nil
        let run = ContestRun(week: currentRun.week, game: game)
        lastRun = run
        notebook.add(run)
        if notebook.waiting != nil { Task { await refresh() } }
    }

    private var isPlaying: Bool { token != nil && me?.isBanned != true }

    /// Runs while the game is open. It keeps a fresh reef ready, sends what is still waiting and notices a new week.
    func keepReady() async {
        while !Task.isCancelled {
            await prepareRun()
            if server != nil, notebook.waiting != nil || notebook.isPageOld(at: .now) { await refresh() }
            try? await Task.sleep(for: .seconds(30))
        }
    }

    private func prepareRun() async {
        guard let server, let token, isPlaying, !isPreparing else { return }
        if let nextRun, notebook.canStart(nextRun, at: .now, sparing: 120) { return }
        isPreparing = true
        defer { isPreparing = false }
        let newest = try? await server.startRun(token: token)
        // The player may have left in the meantime.
        guard token == self.token else { return }
        if let newest { nextRun = newest }
        isNextRunMissing = newest == nil && nextRun.map { !notebook.canStart($0, at: .now) } ?? true
    }

    /// Sends the waiting run and loads the newest scores.
    func refresh() async {
        guard server != nil else { return }
        needsRefresh = true
        if refreshing == nil {
            refreshing = Task {
                while needsRefresh {
                    needsRefresh = false
                    await refreshOnce()
                }
                refreshing = nil
            }
        }
        await refreshing?.value
    }

    private func refreshOnce() async {
        guard let server else { return }
        let token = token
        let isSent = await sendWaitingRun(to: server)
        do {
            // Loads even if the run did not get through, so a run that cannot be sent never hides the scores.
            let newest = try await server.page(token: token)
            // The player may have entered or left in the meantime.
            guard token == self.token else { return needsRefresh = true }
            if token != nil, newest.me == nil { forgetPlayer() }
            notebook.save(newest, receivedAt: .now)
            page = newest
            problem = isSent ? nil : .unsent
        } catch {
            problem = .offline
        }
    }

    /// Returns false if the run has to be sent again later.
    private func sendWaitingRun(to server: ContestServer) async -> Bool {
        guard let token, let run = notebook.waiting else { return true }
        do {
            try await server.submit(run, token: token)
        } catch ContestProblem.refused("too_busy") {
            return false
        } catch ContestProblem.refused(let reason) {
            // Sending it again would not help. It was paused for too long, for example, or its week is over.
            if run == lastRun, ["too_late", "week_is_over"].contains(reason) {
                lastRunNote = "This run arrived too late to count for the contest"
            }
        } catch {
            return false
        }
        notebook.remove(run)
        return true
    }

    // MARK: Player

    func enter(nickname: String) async throws {
        #if DEBUG
            if SampleContest.isOn { return page = SampleContest.page(nickname: nickname) }
        #endif
        guard let server else { throw ContestProblem.offline }
        // An earlier try got through, but its answer did not. Entering again would make a second entry.
        if token != nil { return try await loadEntry() }
        let token = try await server.enter(nickname: nickname, rulesVersion: OfficialRules.shared.version)
        guard Keychain.save(token, as: Self.tokenName) else {
            // Without its key the entry would be lost, and the nickname with it.
            try? await server.leave(token: token)
            throw ContestProblem.refused("not_saved")
        }
        self.token = token
        try await loadEntry()
    }

    private func loadEntry() async throws {
        await refresh()
        guard me != nil else { throw ContestProblem.offline }
        await prepareRun()
    }

    func rename(_ nickname: String) async throws {
        #if DEBUG
            if SampleContest.isOn { return page = SampleContest.page(nickname: nickname) }
        #endif
        guard let server, let token else { throw ContestProblem.offline }
        try await server.rename(nickname, token: token)
        await refresh()
    }

    func startClaim(email: String) async throws {
        #if DEBUG
            if SampleContest.isOn { return page = SampleContest.page(nickname: me?.nickname, prize: "codeSent") }
        #endif
        guard let server, let token else { throw ContestProblem.offline }
        try await server.startClaim(email: email, token: token)
        await refresh()
    }

    func finishClaim(code: String) async throws {
        #if DEBUG
            if SampleContest.isOn { return page = SampleContest.page(nickname: me?.nickname, prize: "claimed") }
        #endif
        guard let server, let token else { throw ContestProblem.offline }
        do {
            try await server.finishClaim(code: code, token: token)
        } catch {
            // The code may have run out, and the page then says so.
            await refresh()
            throw error
        }
        await refresh()
    }

    /// Deletes the player's name and scores from the server and this device. A claimed prize stays claimed.
    func leave() async throws {
        #if DEBUG
            if SampleContest.isOn { return page = SampleContest.page(nickname: nil) }
        #endif
        guard let server, let token else { throw ContestProblem.offline }
        try await server.leave(token: token)
        forgetPlayer()
        page = nil
        await refresh()
    }

    private func forgetPlayer() {
        Keychain.save(nil, as: Self.tokenName)
        token = nil
        nextRun = nil
        currentRun = nil
        isNextRunMissing = false
        lastRun = nil
        lastRunNote = nil
        notebook.erase()
    }
}

#if DEBUG
    /// Made-up entries for test screenshots, started with `-sampleContest practice`, `live`, `entered` or `won`.
    /// Never part of a release build.
    enum SampleContest {
        private static var kind: String? { UserDefaults.standard.string(forKey: "sampleContest") }
        static var isOn: Bool { kind != nil }
        static var isEntered: Bool { kind == "entered" || kind == "won" }

        static func page(nickname: String?, prize: String = "offered") -> ContestPage? {
            let now = Date.now
            let isPractice = kind == "practice"
            let launch = now.addingTimeInterval(isPractice ? 475_473 : -864_000)
            let row = { (rank: Int, name: String, score: Int) in
                #"{ "rank": \#(rank), "nickname": "\#(name)", "score": \#(score), "isMe": false }"#
            }
            let rows = (1...25).map { row($0, "Test player \($0)", 180 - $0 * 6) }.joined(separator: ",")
            let top = (1...3).map { row($0, "Test player \($0)", 150 - $0 * 20) }.joined(separator: ",")
            let won = kind == "won"
                ? #"{ "week": "2027-01-04", "state": "\#(prize)", "claimBy": 1801072800000 }"# : "null"
            let me = nickname.map {
                #"{ "nickname": "\#($0)", "isBanned": false, "score": 12, "rank": 41, "prize": \#(won) }"#
            }
            let winners = isPractice ? "[]" : #"[{ "week": "2027-01-04", "top": [\#(top)] }]"#
            let text = """
                { "now": \(now.timeIntervalSince1970 * 1000), "launchesAt": \(launch.timeIntervalSince1970 * 1000),
                  "prize": "$10", "sponsor": null, "contact": null, "isPractice": \(isPractice),
                  "week": { "id": "2027-01-11", "startsAt": 0, "endsAt": 0 },
                  "rows": [\(rows)], "me": \(me ?? "null"),
                  "winners": \(winners) }
                """
            return try? JSONDecoder().decode(ContestPage.self, from: Data(text.utf8))
        }
    }
#endif
