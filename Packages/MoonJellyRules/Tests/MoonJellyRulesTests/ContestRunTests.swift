import MoonJellyRules
import XCTest

final class ContestRunTests: XCTestCase {
    /// Plays good and careless runs. The server's tests read the file and must reach the same scores.
    func testEveryRunCanBePlayedAgainFromItsTaps() throws {
        var recordings: [ContestRun] = []
        for number in 1...300 {
            // Small ones too, which need zeros in front when they are sent.
            let seed = number % 10 == 0 ? UInt64(number) : UInt64(number) &* 0xD134_2543_DE82_EF95
            // Two long ones, to time how long the server needs for them.
            let gaps = number == 1 ? 400 : number == 2 ? 200 : 100
            let game = try number <= 30 ? carefulRun(seed: seed, gaps: gaps) : carelessRun(seed: seed)
            XCTAssertEqual(game.phase, .over)
            XCTAssertEqual(game.seed, seed)

            var copy = GameState(seed: seed)
            var taps = game.taps[...]
            for step in 0..<game.stepsPlayed {
                XCTAssertNotEqual(copy.phase, .over)
                if taps.first == step {
                    copy.pulse()
                    taps.removeFirst()
                }
                copy.step()
            }
            XCTAssertEqual(copy, game)
            let recording = ContestRun(
                week: "2027-01-04", ticket: "1799863200000-0123456789abcdef", game: game)
            XCTAssertEqual(recording.seed.count, 16)
            XCTAssertEqual(UInt64(recording.seed, radix: 16), seed)
            recordings.append(recording)
        }
        if let path = ProcessInfo.processInfo.environment["SWIFT_RUNS"] {
            try JSONEncoder().encode(recordings).write(to: URL(fileURLWithPath: path))
        }
    }

    func testAChosenSeedOnlyChangesARunThatIsStarting() {
        var game = GameState(seed: 1)
        XCTAssertTrue(game.isWaitingToStart)
        game.pulse(newSeed: 50)
        XCTAssertEqual(game.seed, 50)
        XCTAssertEqual(game.reef, Reef(seed: 50))
        XCTAssertFalse(game.isWaitingToStart)
        game.pulse(newSeed: 60)
        XCTAssertEqual(game.seed, 50)
        XCTAssertEqual(game.taps, [0], "Two taps in one timestep count once.")

        while game.phase == .running { game.step() }
        XCTAssertFalse(game.pulse(newSeed: 70))
        XCTAssertEqual(game.seed, 50)
        while !game.canRestart { game.step() }
        XCTAssertTrue(game.isWaitingToStart)
        game.pulse(newSeed: 70)
        XCTAssertEqual(game.seed, 70)
        XCTAssertEqual(game.taps, [0])
    }

    /// Clears that many gaps, then sinks.
    private func carefulRun(seed: UInt64, gaps: Int) throws -> GameState {
        let plan = try XCTUnwrap(PathFinder.taps(seed: seed, gaps: gaps, margin: 0))
        var game = GameState(seed: 0)
        for tap in plan.dropLast() {
            if tap { game.pulse(newSeed: seed) }
            for _ in 0..<PathFinder.stepsPerDecision { game.step() }
        }
        while game.phase == .running { game.step() }
        return game
    }

    /// Taps a little too early or too late until it hits something.
    private func carelessRun(seed: UInt64) -> GameState {
        var random = SeededRandom(seed: seed)
        var game = GameState(seed: seed)
        game.pulse()
        var wait = 0
        while game.phase == .running, game.stepsPlayed < 60 * 120 {
            wait -= 1
            let edge = game.reef.nextRock?.gapBottom ?? 0
            if wait <= 0, game.jelly.y < edge + 14 + 34 * random.unit() {
                game.pulse()
                wait = 9
            }
            game.step()
        }
        while game.phase == .running { game.step() }
        return game
    }
}
