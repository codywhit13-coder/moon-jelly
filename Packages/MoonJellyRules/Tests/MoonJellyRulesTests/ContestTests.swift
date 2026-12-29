import MoonJellyRules
import XCTest

final class ContestTests: XCTestCase {
    private let suiteName = "ContestTests"
    private var defaults: UserDefaults!
    private var notebook: ContestNotebook!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        notebook = ContestNotebook(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    /// The same example the server's tests compare with their real answer.
    private func examplePage(_ changes: [(String, String)] = []) throws -> ContestPage {
        let root = URL(fileURLWithPath: #filePath).pathComponents.dropLast(5).joined(separator: "/").dropFirst()
        var text = try String(contentsOfFile: "\(root)/server/test/page.json", encoding: .utf8)
        for (old, new) in changes {
            XCTAssertTrue(text.contains(old), old)
            text = text.replacingOccurrences(of: old, with: new)
        }
        return try JSONDecoder().decode(ContestPage.self, from: Data(text.utf8))
    }

    private func run(week: String = "2027-01-11", seed: UInt64 = 9, gaps: Int, extraSteps: Int = 0) throws -> ContestRun {
        let plan = try XCTUnwrap(PathFinder.taps(seed: seed, gaps: gaps, margin: 6))
        var game = GameState(seed: seed)
        for tap in plan.dropLast() {
            if tap { game.pulse() }
            for _ in 0..<PathFinder.stepsPerDecision { game.step() }
        }
        for _ in 0..<extraSteps { game.step() }
        return ContestRun(week: week, ticket: "1799863200000-0123456789abcdef", game: game)
    }

    func testPracticeEndsAndWeeksChangeAtMidnightInChicago() throws {
        let schedule = try XCTUnwrap(ContestSchedule(day: "2027-01-04"))
        let launch = try date("2027-01-04T06:00:00Z")
        XCTAssertEqual(schedule.launch, launch)
        XCTAssertEqual(schedule.launchDay, "Jan 4, 2027")
        XCTAssertEqual(schedule.phase(at: launch.addingTimeInterval(-1)), .practice(until: launch))
        let secondWeek = try date("2027-01-11T06:00:00Z")
        XCTAssertEqual(schedule.phase(at: launch), .live(until: secondWeek))
        XCTAssertEqual(schedule.phase(at: secondWeek.addingTimeInterval(-1)), .live(until: secondWeek))
        XCTAssertEqual(schedule.phase(at: secondWeek), .live(until: try date("2027-01-18T06:00:00Z")))
        // The clocks change during these two weeks.
        XCTAssertEqual(schedule.phase(at: try date("2027-03-10T12:00:00Z")).end, try date("2027-03-15T05:00:00Z"))
        XCTAssertEqual(schedule.phase(at: try date("2027-11-03T12:00:00Z")).end, try date("2027-11-08T06:00:00Z"))
    }

    func testOnlyRealMondaysCanBeTheLaunch() {
        for day in ["", "soon", "2027-01-05", "2027-02-30", "2027-01"] { XCTAssertNil(ContestSchedule(day: day), day) }
    }

    func testCountdownText() throws {
        let end = try date("2027-01-04T06:00:00Z")
        func left(_ seconds: Double) -> ContestSchedule.Countdown {
            ContestSchedule.countdown(from: end.addingTimeInterval(-seconds), to: end)
        }
        XCTAssertEqual(left(5 * 86_400 + 8 * 3_600 + 4 * 60 + 33), .words(["5 days", "8 hours"]))
        XCTAssertEqual(left(86_400 + 3_600), .words(["1 day", "1 hour"]))
        XCTAssertEqual(left(2 * 86_400 + 59), .words(["2 days"]))
        XCTAssertEqual(left(86_400), .words(["1 day"]))
        // The last day has a clock.
        XCTAssertEqual(left(86_399), .clock("23:59:59"))
        XCTAssertEqual(left(59.2), .clock("00:01:00"))
        XCTAssertEqual(left(0), .clock("00:00:00"))
        XCTAssertEqual(left(-50), .clock("00:00:00"))
    }

    func testTheServersAnswerIsUnderstood() throws {
        let page = try examplePage()
        XCTAssertEqual(page.prize, "$10")
        XCTAssertEqual(page.sponsor, "Example Co LLC")
        XCTAssertEqual(page.schedule.launchDay, "Jan 4, 2027")
        XCTAssertEqual(page.me?.prize?.state, .claimed)
        XCTAssertEqual(page.me?.prize?.lastDay, "Jan 27, 2027")
        XCTAssertEqual(page.myRow, .init(rank: 2, nickname: "Coral Comet 2", score: 5, isMe: true))
        XCTAssertEqual(page.winners.first?.top.first?.nickname, "Coral Comet 2")
        XCTAssertNil(try examplePage([(#""score": 5, "rank": 2"#, #""score": null, "rank": null"#)]).myRow)
        XCTAssertNil(try examplePage([(#""Lunar Otter 2", "score": 8, "isMe": false"#, #""Coral Comet 2", "score": 8, "isMe": true"#)]).myRow)
    }

    func testARunCanStartUntilTheServersClockSaysNo() throws {
        let root = URL(fileURLWithPath: #filePath).pathComponents.dropLast(5).joined(separator: "/").dropFirst()
        let text = try String(contentsOfFile: "\(root)/server/test/open-run.json", encoding: .utf8)
        let open = try JSONDecoder().decode(OpenRun.self, from: Data(text.utf8))
        XCTAssertEqual(open.week, "2027-01-11")
        XCTAssertEqual(open.reef, 255)

        // This device's clock is an hour fast. The run has to start by 18:10 on the server's clock.
        let now = try date("2027-01-13T19:00:00Z")
        notebook.save(try examplePage(), receivedAt: now)
        XCTAssertEqual(notebook.serverTime(at: now), try date("2027-01-13T18:00:00Z"))
        XCTAssertTrue(notebook.canStart(open, at: try date("2027-01-13T19:09:59Z")))
        XCTAssertFalse(notebook.canStart(open, at: try date("2027-01-13T19:10:00Z")))
        XCTAssertTrue(notebook.isFresh(open, at: try date("2027-01-13T19:07:59Z")))
        XCTAssertFalse(notebook.isFresh(open, at: try date("2027-01-13T19:08:00Z")))

        // Nothing newer can be had just before the week ends.
        let last = try JSONDecoder().decode(
            OpenRun.self, from: Data(text.replacingOccurrences(of: "1799863800000", with: "1800252000000").utf8))
        XCTAssertTrue(notebook.isFresh(last, at: try date("2027-01-18T06:59:50Z")))
        XCTAssertFalse(notebook.isFresh(last, at: try date("2027-01-18T07:00:00Z")))
    }

    func testAPageIsOldOnceItsWeekHasEnded() throws {
        XCTAssertTrue(notebook.isPageOld(at: .now), "There is none yet.")
        notebook.save(try examplePage(), receivedAt: try date("2027-01-13T18:00:00Z"))
        XCTAssertFalse(notebook.isPageOld(at: try date("2027-01-18T05:59:59Z")))
        XCTAssertTrue(notebook.isPageOld(at: try date("2027-01-18T06:00:00Z")))
    }

    func testTheBestRunsWaitToBeSent() throws {
        let first = try run(gaps: 6)
        let equal = try run(gaps: 6, extraSteps: 1)
        XCTAssertEqual(first.score, equal.score)
        XCTAssertNotEqual(first, equal)
        notebook.add(first)
        notebook.add(equal)
        XCTAssertEqual(notebook.waiting, [first, equal], "Of equal scores, the earlier run goes first.")
        let better = try run(seed: 10, gaps: 14)
        notebook.add(better)
        XCTAssertEqual(ContestNotebook(defaults: defaults).waiting, [better, first, equal])
        notebook.markSent(first)
        XCTAssertEqual(notebook.waiting, [better], "It came in while the other one was being sent.")
        notebook.add(first)
        notebook.remove(better)
        XCTAssertEqual(notebook.waiting, [first], "The best one was too late, but the next one can still count.")
        notebook.markSent(first)
        XCTAssertEqual(notebook.waiting, [])

        // The server already has 5 points from this week.
        notebook.save(try examplePage(), receivedAt: .now)
        notebook.add(try run(gaps: 2))
        XCTAssertEqual(notebook.waiting, [])
        let nextWeek = try run(week: "2027-01-18", gaps: 2)
        notebook.add(nextWeek)
        notebook.markSent(better)
        XCTAssertEqual(notebook.waiting, [nextWeek])
        notebook.erase()
        XCTAssertEqual(notebook.waiting, [])
        XCTAssertNil(notebook.page)
    }
}
