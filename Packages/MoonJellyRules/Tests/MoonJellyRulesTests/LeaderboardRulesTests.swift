import XCTest

@testable import MoonJellyRules

final class LeaderboardRulesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// A run that lasts exactly as long as its gaps need.
    private func run(score: Int, daysAgo: Double = 0) -> RunResult {
        RunResult(
            score: score, gapsPassed: score, duration: RunResult.fastestTime(forGaps: score) + 0.5,
            date: now.addingTimeInterval(-daysAgo * 86_400))
    }

    func testRanksMatchTheirScores() {
        XCTAssertEqual(Rank.allCases.map(\.score), [0, 10, 25, 50, 75, 100, 125, 150, 200])
        XCTAssertEqual(Rank.earned(by: 0), .drifter)
        XCTAssertEqual(Rank.earned(by: 9), .drifter)
        XCTAssertEqual(Rank.earned(by: 10), .ripple)
        XCTAssertEqual(Rank.earned(by: 74), .tide)
        XCTAssertEqual(Rank.earned(by: 75), .undertow)
        XCTAssertEqual(Rank.earned(by: 100), .moon)
        XCTAssertEqual(Rank.earned(by: 199), .leviathan)
        XCTAssertEqual(Rank.earned(by: 5_000), .eclipse)
        XCTAssertEqual(Rank.next(after: 24), .current)
        XCTAssertEqual(Rank.next(after: 25), .tide)
        XCTAssertNil(Rank.next(after: 200))
    }

    func testPlacesChangeWithTheScore() {
        XCTAssertEqual(Place.allCases.count, Config.placeScores.count)
        XCTAssertEqual([0, 9, 10, 24, 25, 49, 50, 999].map { Place.reached(by: $0).rawValue }, [0, 0, 1, 1, 2, 2, 3, 3])
    }

    func testTargetIsTheClosestPlayerAheadOrTheNextRank() {
        let rivals = [
            Rival(name: "Bo", score: 40), Rival(name: "Ana", score: 32), Rival(name: "Cy", score: 0),
        ]
        XCTAssertEqual(NextTarget.choose(score: 0, rivals: rivals)?.text, "Ana at 32")
        XCTAssertEqual(NextTarget.choose(score: 0, rivals: rivals)?.score, 32)
        XCTAssertEqual(NextTarget.choose(score: 12, rivals: [])?.score, 25)
        XCTAssertEqual(NextTarget.choose(score: 32, rivals: rivals)?.text, "Ana at 32")
        XCTAssertEqual(NextTarget.choose(score: 33, rivals: rivals)?.text, "Bo at 40")
        XCTAssertEqual(NextTarget.choose(score: 41, rivals: rivals)?.text, "Tide at 50")
        XCTAssertEqual(NextTarget.choose(score: 0, rivals: [])?.text, "Ripple at 10")
        XCTAssertNil(NextTarget.choose(score: 250, rivals: rivals))
        let long = [Rival(name: "A very long player name", score: 5)]
        XCTAssertEqual(NextTarget.choose(score: 0, rivals: long)?.text, "A very long p… at 5")
    }

    func testRealRunsAreAlwaysPossible() throws {
        for seed in 0..<20 as Range<UInt64> {
            let taps = try XCTUnwrap(PathFinder.taps(seed: seed, gaps: 90, margin: 0))
            var game = GameState(seed: seed)
            for tap in taps.dropLast() {
                if tap { game.pulse() }
                for _ in 0..<PathFinder.stepsPerDecision {
                    if game.step() != nil {
                        let result = game.result(date: now)
                        XCTAssertTrue(result.isPossible, "\(result)")
                    }
                }
            }
            XCTAssertGreaterThanOrEqual(game.result(date: now).gapsPassed, 90)
        }
    }

    func testImpossibleRunsAreRejected() {
        func isPossible(_ score: Int, gaps: Int, seconds: Double) -> Bool {
            RunResult(score: score, gapsPassed: gaps, duration: seconds, date: now).isPossible
        }
        XCTAssertTrue(isPossible(0, gaps: 0, seconds: 0.5))
        XCTAssertTrue(isPossible(20, gaps: 10, seconds: 20))
        XCTAssertFalse(isPossible(21, gaps: 10, seconds: 20), "More than 2 points a gap")
        XCTAssertFalse(isPossible(9, gaps: 10, seconds: 20), "Less than 1 point a gap")
        XCTAssertFalse(isPossible(10, gaps: 10, seconds: 12), "Faster than the rocks move")
        XCTAssertFalse(isPossible(-1, gaps: -1, seconds: 20))
        XCTAssertFalse(isPossible(999_999, gaps: 999_999, seconds: 60))
        XCTAssertFalse(isPossible(5, gaps: 5, seconds: .infinity))
        XCTAssertFalse(isPossible(5, gaps: 5, seconds: .nan))
    }

    func testOutboxKeepsWhatEachBoardNeedsAndSurvivesARestart() throws {
        let name = "ScoreOutboxTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        let outbox = ScoreOutbox(defaults: defaults)
        outbox.add(run(score: 40, daysAgo: 9))
        outbox.add(run(score: 12, daysAgo: 3))
        outbox.add(run(score: 20, daysAgo: 2))
        outbox.add(run(score: 0))
        outbox.add(RunResult(score: 900, gapsPassed: 900, duration: 3, date: now))
        XCTAssertEqual(outbox.runs.map(\.score), [40, 20])

        let reopened = ScoreOutbox(defaults: defaults)
        let weekStart = now.addingTimeInterval(-5 * 86_400)
        XCTAssertEqual(reopened.runs.best()?.score, 40)
        XCTAssertEqual(reopened.runs.best(since: weekStart)?.score, 20)
        XCTAssertNil(reopened.runs.best(since: now))

        // A run that ends while the others are being sent must stay.
        let sent = reopened.runs
        reopened.add(run(score: 15))
        reopened.remove(sent)
        XCTAssertEqual(reopened.runs.map(\.score), [15])
    }

    func testChangedSaveDataIsIgnored() throws {
        let name = "ScoreOutboxTamperTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let fake = [RunResult(score: 5_000, gapsPassed: 10, duration: 20, date: now)]
        defaults.set(try JSONEncoder().encode(fake), forKey: "unsentRuns")
        XCTAssertEqual(ScoreOutbox(defaults: defaults).runs, [])
        defaults.set(Data("nonsense".utf8), forKey: "unsentRuns")
        XCTAssertEqual(ScoreOutbox(defaults: defaults).runs, [])
    }
}
