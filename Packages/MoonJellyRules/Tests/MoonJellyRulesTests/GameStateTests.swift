import MoonJellyRules
import XCTest

final class GameStateTests: XCTestCase {
    func testNothingMovesBeforeTheFirstTap() {
        var game = GameState(seed: 1)
        let start = game
        for _ in 0..<240 { game.step() }
        XCTAssertEqual(game, start)
    }

    func testTapSetsUpwardSpeed() {
        var game = GameState(seed: 1)
        game.pulse()
        XCTAssertEqual(game.phase, .running)
        XCTAssertEqual(game.jelly.velocity, 430)
        game.step()
        game.pulse()
        XCTAssertEqual(game.jelly.velocity, 430, "Taps set the speed. They do not add up.")
    }

    func testOnePulseRisesAboutSixtyTwoUnits() {
        var jelly = Jelly()
        jelly.pulse()
        while jelly.velocity > 0 { jelly.step() }
        XCTAssertEqual(jelly.y - Jelly.startY, 430 * 430 / (2 * 1500), accuracy: 0.1)
    }

    func testFallSpeedIsLimitedAndTheFloorEndsTheRun() {
        var game = GameState(seed: 1)
        game.pulse()
        var fastestFall = 0.0
        var events: [GameEvent] = []
        for _ in 0..<600 where game.phase == .running {
            if let event = game.step() { events.append(event) }
            fastestFall = min(fastestFall, game.jelly.velocity)
        }
        XCTAssertEqual(fastestFall, -470)
        XCTAssertEqual(game.phase, .over)
        XCTAssertTrue(game.jelly.touchesFloor)
        XCTAssertEqual(events, [.crash])
        XCTAssertEqual(game.score, 0)
    }

    func testTopStopsTheJellyWithoutEndingTheRun() {
        var game = GameState(seed: 1)
        for _ in 0..<120 {
            game.pulse()
            game.step()
        }
        XCTAssertEqual(game.phase, .running)
        XCTAssertEqual(game.jelly.y, Config.playHeight - Config.jellyRadius)
    }

    func testRestartWaitsBrieflyThenStartsFresh() {
        var game = GameState(seed: 3)
        game.pulse()
        for _ in 0..<600 where game.phase == .running { game.step() }
        let crashed = game
        XCTAssertFalse(game.pulse())
        XCTAssertEqual(game, crashed, "A tap right after the crash is ignored.")

        let wait = Int((Config.restartDelay / Config.timestep).rounded(.up)) + 1
        for _ in 0..<wait { game.step() }
        XCTAssertTrue(game.canRestart)
        XCTAssertTrue(game.pulse())
        XCTAssertEqual(game.phase, .running)
        XCTAssertEqual(game.score, 0)
        XCTAssertEqual(game.jelly.y, Jelly.startY)
        XCTAssertEqual(game.reef.rocks.first?.left, Config.firstRockX)
        XCTAssertNotEqual(game.reef, crashed.reef)
    }

    func testReturningToTheStartWaitsForATap() {
        var game = GameState(seed: 4)
        game.pulse()
        for _ in 0..<60 { game.step() }
        XCTAssertEqual(game.phase, .running)
        let oldRocks = game.reef.rocks.map(\.gapCenter)

        game.returnToStart()
        XCTAssertEqual(game.phase, .ready)
        XCTAssertEqual(game.score, 0)
        XCTAssertEqual(game.stepsPlayed, 0)
        XCTAssertEqual(game.jelly, Jelly())
        XCTAssertNotEqual(game.reef.rocks.map(\.gapCenter), oldRocks)
        let waiting = game
        for _ in 0..<60 { game.step() }
        XCTAssertEqual(game, waiting)
    }

    func testScoreMatchesHowCloseEachGapWas() throws {
        var closeShaves = 0
        var ordinary = 0
        for seed in 0..<20 as Range<UInt64> {
            let taps = try XCTUnwrap(PathFinder.taps(seed: seed, gaps: 60, margin: 0))
            var game = GameState(seed: seed)
            var expected = 0
            var closest = Double.infinity
            for tap in taps.dropLast() {
                if tap { game.pulse() }
                for _ in 0..<PathFinder.stepsPerDecision {
                    let gapsBefore = game.reef.gapsPassed
                    let event = game.step()
                    if game.reef.gapsPassed > gapsBefore {
                        let isClose = closest <= 9
                        expected += isClose ? 2 : 1
                        closeShaves += isClose ? 1 : 0
                        ordinary += isClose ? 0 : 1
                        closest = .infinity
                        XCTAssertEqual(event, isClose ? .closeShave : .point)
                    } else {
                        XCTAssertNil(event)
                        for rock in game.reef.rocks where rock.number == game.reef.gapsPassed {
                            closest = min(closest, rock.clearance(x: 96, y: game.jelly.y, radius: 13))
                        }
                    }
                    XCTAssertEqual(game.score, expected)
                }
            }
        }
        XCTAssertGreaterThan(closeShaves, 0)
        XCTAssertGreaterThan(ordinary, 0)
    }
}
