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

    private func run(week: String = "2027-01-11", number: Int, gaps: Int) throws -> ContestRun {
        let plan = try XCTUnwrap(PathFinder.taps(seed: 9, gaps: gaps, margin: 6))
        var game = GameState(seed: 9)
        for tap in plan.dropLast() {
            if tap { game.pulse() }
            for _ in 0..<PathFinder.stepsPerDecision { game.step() }
        }
        return ContestRun(week: week, number: number, game: game)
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
        func text(_ seconds: Double) -> String {
            let left = ContestSchedule.countdown(from: end.addingTimeInterval(-seconds), to: end)
            return [left.days, left.clock].compactMap { $0 }.joined(separator: " ")
        }
        XCTAssertEqual(text(5 * 86_400 + 12 * 3_600 + 4 * 60 + 33), "5 days 12:04:33")
        XCTAssertEqual(text(86_400), "1 day 00:00:00")
        XCTAssertEqual(text(59.2), "00:01:00")
        XCTAssertEqual(text(0), "00:00:00")
        XCTAssertEqual(text(-50), "00:00:00")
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

    func testRunNumbersGoUpAndSurviveARestart() throws {
        let now = try date("2027-01-13T18:00:00Z")
        XCTAssertNil(notebook.startRun(at: now), "The reefs are not known yet.")
        notebook.save(try examplePage(), receivedAt: now)

        let first = try XCTUnwrap(notebook.startRun(at: now))
        XCTAssertEqual(first.number, 4, "The server has already seen three.")
        XCTAssertEqual(first.week, "2027-01-11")
        XCTAssertEqual(first.seed, ContestRun.seed(week: 255, number: 4))
        XCTAssertEqual(ContestNotebook(defaults: defaults).startRun(at: now)?.number, 5)

        // A new week starts from 1 again.
        let next = [("2027-01-11", "2027-01-18"), ("1799647200000", "1800252000000"), (#""endsAt": 1800252000000"#, #""endsAt": 1800856800000"#), (#""lastRun": 3"#, #""lastRun": 0"#)]
        notebook.save(try examplePage(next), receivedAt: now)
        XCTAssertNil(notebook.startRun(at: now), "That week has not begun.")
        XCTAssertEqual(notebook.startRun(at: now.addingTimeInterval(7 * 86_400))?.number, 1)
    }

    func testTheServersClockDecidesWhenAWeekEnds() throws {
        let page = try examplePage()
        // This device's clock is an hour fast.
        let now = try date("2027-01-13T19:00:00Z")
        notebook.save(page, receivedAt: now)
        XCTAssertEqual(notebook.serverTime(at: now), try date("2027-01-13T18:00:00Z"))
        XCTAssertNotNil(notebook.startRun(at: try date("2027-01-18T06:59:59Z")))
        XCTAssertNil(notebook.startRun(at: try date("2027-01-18T07:00:00Z")))
    }

    func testOnlyPlayersWhoEnteredGetContestReefs() throws {
        let now = try date("2027-01-13T18:00:00Z")
        let page = try JSONEncoder().encode(try examplePage())
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: page) as? [String: Any])
        fields["me"] = nil
        let signedOut = try JSONDecoder().decode(ContestPage.self, from: JSONSerialization.data(withJSONObject: fields))
        XCTAssertNil(signedOut.me)
        notebook.save(signedOut, receivedAt: now)
        XCTAssertNil(notebook.startRun(at: now))
        notebook.save(try examplePage([(#""isBanned": false"#, #""isBanned": true"#)]), receivedAt: now)
        XCTAssertNil(notebook.startRun(at: now))
    }

    func testOnlyTheBestRunWaitsToBeSent() throws {
        notebook.add(try run(number: 1, gaps: 6))
        XCTAssertEqual(notebook.waiting?.number, 1)
        notebook.add(try run(number: 2, gaps: 6))
        XCTAssertEqual(notebook.waiting?.number, 1, "An equal score keeps the earlier run.")
        let better = try run(number: 3, gaps: 12)
        notebook.add(better)
        XCTAssertEqual(ContestNotebook(defaults: defaults).waiting, better)
        notebook.remove(try run(number: 1, gaps: 6))
        XCTAssertEqual(notebook.waiting, better, "It replaced the one that was sent.")
        notebook.remove(better)
        XCTAssertNil(notebook.waiting)

        // The server already has 5 points from this week.
        notebook.save(try examplePage(), receivedAt: .now)
        notebook.add(try run(number: 4, gaps: 2))
        XCTAssertNil(notebook.waiting)
        notebook.add(try run(week: "2027-01-18", number: 1, gaps: 2))
        XCTAssertEqual(notebook.waiting?.week, "2027-01-18")
        notebook.erase()
        XCTAssertNil(notebook.waiting)
        XCTAssertNil(notebook.page)
    }
}
