import Foundation

/// What the contest server says about the current week. `server/test/page.json` is an example.
public struct ContestPage: Codable, Equatable, Sendable {
    public struct Week: Codable, Equatable, Sendable {
        /// The Monday it begins, such as "2027-01-04".
        public let id: String
        let startsAt: Double
        let endsAt: Double
        /// 16 hex digits that decide the week's reefs.
        let seed: String
    }

    public struct Row: Codable, Equatable, Sendable {
        public let rank: Int
        public let nickname: String
        public let score: Int
        public let isMe: Bool

        public init(rank: Int, nickname: String, score: Int, isMe: Bool) {
            self.rank = rank
            self.nickname = nickname
            self.score = score
            self.isMe = isMe
        }
    }

    public struct Me: Codable, Equatable, Sendable {
        public let nickname: String
        public let isBanned: Bool
        /// Missing until the player has a score this week.
        public let score: Int?
        public let rank: Int?
        /// The highest run number the server has seen from this player this week.
        let lastRun: Int
        /// A prize that still has to be claimed or paid.
        public let prize: Prize?
    }

    public struct Prize: Codable, Equatable, Sendable {
        /// `codeSent` lasts until the code in the adult's email runs out.
        public enum State: String, Codable, Sendable { case offered, codeSent, claimed }

        public let week: String
        public let state: State
        let claimBy: Double

        /// The last day to claim it, such as "Jan 25, 2027".
        public var lastDay: String { ContestSchedule.day(of: Date(timeIntervalSince1970: claimBy / 1000)) }
    }

    public struct Winners: Codable, Equatable, Sendable {
        public let week: String
        public let top: [Row]
    }

    let now: Double
    let launchesAt: Double
    public let prize: String
    /// Who runs the contest and how to reach them, for the official rules.
    public let sponsor: String?
    public let contact: String?
    public let isPractice: Bool
    public let week: Week
    public let rows: [Row]
    public let me: Me?
    public let winners: [Winners]

    public var schedule: ContestSchedule { ContestSchedule(launch: date(launchesAt)) }

    /// The player's own row, when it is not already in `rows`.
    public var myRow: Row? {
        guard let me, let rank = me.rank, let score = me.score, !rows.contains(where: \.isMe) else { return nil }
        return Row(rank: rank, nickname: me.nickname, score: score, isMe: true)
    }

    func date(_ milliseconds: Double) -> Date { Date(timeIntervalSince1970: milliseconds / 1000) }
}
