import GameKit
import MoonJellyRules

/// The boards set up in App Store Connect.
enum Leaderboard: String, CaseIterable, Sendable {
    case allTime = "com.codywhit13.moonjelly.alltime"
    case weekly = "com.codywhit13.moonjelly.weekly"

    var title: String {
        switch self {
        case .allTime: "All time"
        case .weekly: "This week"
        }
    }
}

struct LeaderboardPage: Sendable {
    struct Row: Identifiable, Sendable {
        let id: String
        let rank: Int
        let name: String
        let score: Int
        let isMe: Bool
    }

    let rows: [Row]
    /// The player's own row, when it is not already in `rows`.
    let myRow: Row?
    /// False until a weekly board opens for the first time.
    var isOpen = true
    /// When a board that is not open yet will open, if Game Center says so.
    var opensOn: Date?
}

/// Talks to Game Center and turns its answers into plain values.
enum GameCenterRequests {
    private static let pageLength = 25

    static func send(_ runs: [RunResult]) async throws {
        if let best = runs.best() { try await submit(best.score, to: .allTime) }

        // A score only counts for the week it was made in.
        let weekly = try await load(.weekly)
        if let weekStart = weekly.startDate, let best = runs.best(since: weekStart) {
            try await submit(best.score, to: .weekly)
        }
    }

    static func page(of board: Leaderboard) async throws -> LeaderboardPage {
        let leaderboard = try await load(board)
        let (mine, entries, _) = try await leaderboard.loadEntries(
            for: .global, timeScope: .allTime, range: NSRange(location: 1, length: pageLength))
        let myID = mine?.player.gamePlayerID
        let rows = entries.map { row(for: $0, myID: myID) }
        if rows.isEmpty, board == .weekly {
            // Before the first week, only the next start date may be known.
            let dates = [leaderboard.startDate, leaderboard.nextStartDate].compactMap { $0 }
            if !dates.contains(where: { $0 <= .now }) {
                return LeaderboardPage(rows: [], myRow: nil, isOpen: false, opensOn: dates.min())
            }
        }
        let isListed = rows.contains(where: \.isMe)
        return LeaderboardPage(rows: rows, myRow: isListed ? nil : mine.map { row(for: $0, myID: myID) })
    }

    /// Up to 25 players directly above this one, or the lowest ones for a player without a score.
    /// Also this player's own best score.
    static func playersAhead() async throws -> (rivals: [Rival], ownScore: Int?) {
        let board = try await load(.allTime)
        let (mine, _, playerCount) = try await board.loadEntries(
            for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 1))
        let last = mine.map { $0.rank - 1 } ?? playerCount
        guard last > 0 else { return ([], mine?.score) }
        let first = max(1, last - pageLength + 1)
        let (_, entries, _) = try await board.loadEntries(
            for: .global, timeScope: .allTime, range: NSRange(location: first, length: last - first + 1))
        let myID = mine?.player.gamePlayerID
        let rivals = entries.filter { $0.player.gamePlayerID != myID }
            .map { Rival(name: $0.player.displayName, score: $0.score) }
        return (rivals, mine?.score)
    }

    private static func submit(_ score: Int, to board: Leaderboard) async throws {
        try await GKLeaderboard.submitScore(
            score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board.rawValue])
    }

    private static func load(_ board: Leaderboard) async throws -> GKLeaderboard {
        let boards = try await GKLeaderboard.loadLeaderboards(IDs: [board.rawValue])
        guard let first = boards.first else { throw GKError(.unknown) }
        return first
    }

    private static func row(for entry: GKLeaderboard.Entry, myID: String?) -> LeaderboardPage.Row {
        LeaderboardPage.Row(
            id: entry.player.gamePlayerID, rank: entry.rank, name: entry.player.displayName,
            score: entry.score, isMe: entry.player.gamePlayerID == myID)
    }
}

#if DEBUG
    /// Made-up entries for test screenshots, started with `-sampleLeaderboard YES`. Never part of a release build.
    enum SampleLeaderboard {
        static var isOn: Bool { UserDefaults.standard.bool(forKey: "sampleLeaderboard") }
        static let rivals = [Rival(name: "Test player 9", score: 32)]
        static let page = LeaderboardPage(
            rows: (1...25).map { rank in
                LeaderboardPage.Row(
                    id: "\(rank)", rank: rank, name: "Test player \(rank)", score: 240 - rank * 9,
                    isMe: false)
            },
            myRow: LeaderboardPage.Row(id: "me", rank: 412, name: "Test me", score: 12, isMe: true))
    }
#endif
