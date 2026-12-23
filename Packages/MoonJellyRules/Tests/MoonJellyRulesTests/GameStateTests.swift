import XCTest
@testable import MoonJellyRules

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
        XCTAssertEqual(game.jellyVelocity, 430)
        game.step()
        game.pulse()
        XCTAssertEqual(game.jellyVelocity, 430, "Taps set the speed. They do not add up.")
    }

    func testOnePulseRisesAboutSixtyTwoUnits() {
        var game = GameState(seed: 1)
        game.pulse()
        var highest = game.jellyY
        while game.jellyVelocity > 0 {
            game.step()
            highest = max(highest, game.jellyY)
        }
        XCTAssertEqual(highest - GameState.startY, 430 * 430 / (2 * 1500), accuracy: 0.1)
    }

    func testFallSpeedIsLimitedAndTheFloorEndsTheRun() {
        var game = GameState(seed: 1)
        game.pulse()
        var fastestFall = 0.0
        for _ in 0..<600 where game.phase == .running {
            game.step()
            fastestFall = min(fastestFall, game.jellyVelocity)
        }
        XCTAssertEqual(fastestFall, -470)
        XCTAssertEqual(game.phase, .over)
        XCTAssertLessThanOrEqual(game.jellyY - Config.jellyRadius, Config.floorHeight)
    }

    func testTopStopsTheJellyWithoutEndingTheRun() {
        var game = GameState(seed: 1)
        for _ in 0..<120 {
            game.pulse()
            game.step()
        }
        XCTAssertEqual(game.phase, .running)
        XCTAssertEqual(game.jellyY, Config.playHeight - Config.jellyRadius)
    }

    func testRestartWaitsBrieflyThenStartsFresh() {
        var game = crashedGame(seed: 3)
        let crashed = game
        game.pulse()
        XCTAssertEqual(game, crashed, "A tap right after the crash is ignored.")

        let wait = Int((Config.restartDelay / Config.timestep).rounded(.up)) + 1
        for _ in 0..<wait { game.step() }
        XCTAssertTrue(game.canRestart)
        game.pulse()
        XCTAssertEqual(game.phase, .running)
        XCTAssertEqual(game.jellyY, GameState.startY)
        XCTAssertEqual(game.rocks.first?.left, Config.firstRockX)
        XCTAssertNotEqual(game.rocks, crashed.rocks)
    }

    func testRockCollisionShape() {
        let rock = Rock(left: 100, gapCenter: 300, gapHeight: 160)
        XCTAssertFalse(rock.hits(x: 129, y: 300, radius: 13), "Center of the gap")
        XCTAssertFalse(rock.hits(x: 129, y: 233, radius: 13), "Just touching the lower rock")
        XCTAssertTrue(rock.hits(x: 129, y: 232, radius: 13), "Overlapping the lower rock")
        XCTAssertFalse(rock.hits(x: 129, y: 367, radius: 13), "Just touching the upper rock")
        XCTAssertTrue(rock.hits(x: 129, y: 368, radius: 13), "Overlapping the upper rock")
        XCTAssertTrue(rock.hits(x: 88, y: 100, radius: 13), "Hitting the front face")
        XCTAssertFalse(rock.hits(x: 87, y: 100, radius: 13), "Just touching the front face")
        XCTAssertFalse(rock.hits(x: 90, y: 230, radius: 13), "Rounded past the corner")
        XCTAssertTrue(rock.hits(x: 129, y: 50, radius: 13), "Inside the rock")
    }

    func testGapsStayInBoundsAndCloseToTheLastOne() {
        for seed in 0..<200 as Range<UInt64> {
            var previous: Rock?
            forEachRock(seed: seed, count: 50) { rock in
                XCTAssertGreaterThanOrEqual(rock.gapBottom, Config.floorHeight + Config.minRockLength)
                XCTAssertLessThanOrEqual(rock.gapTop, Config.playHeight - Config.minRockLength)
                let lastCenter = previous?.gapCenter ?? GameState.startY
                XCTAssertLessThanOrEqual(abs(rock.gapCenter - lastCenter), Config.maxGapShift)
                previous = rock
            }
        }
    }

    func testColumnsAreEvenlySpaced() {
        var game = GameState(seed: 9)
        game.pulse()
        for _ in 0..<2400 {
            AutoPlayer.play(&game)
            game.step()
            for (a, b) in zip(game.rocks, game.rocks.dropFirst()) {
                XCTAssertEqual(b.left - a.left, Config.rockSpacing, accuracy: 1e-6)
            }
            XCTAssertGreaterThanOrEqual(game.rocks.last?.left ?? 0, Config.playWidth)
        }
    }

    func testSimulatedPlayerSurvivesTwoMinutesOnEverySeed() {
        for seed in 0..<100 as Range<UInt64> {
            var game = GameState(seed: seed)
            game.pulse()
            for _ in 0..<(120 * 120) where game.phase == .running {
                AutoPlayer.play(&game)
                game.step()
            }
            XCTAssertEqual(game.phase, .running, "Seed \(seed) crashed")
        }
    }

    private func crashedGame(seed: UInt64) -> GameState {
        var game = GameState(seed: seed)
        game.pulse()
        for _ in 0..<600 where game.phase == .running { game.step() }
        XCTAssertEqual(game.phase, .over)
        return game
    }

    /// Visits each new rock in a run played by the simulated player.
    private func forEachRock(seed: UInt64, count: Int, visit: (Rock) -> Void) {
        var game = GameState(seed: seed)
        game.pulse()
        game.rocks.forEach(visit)
        var visited = game.rocks.count
        var lastCenter = game.rocks.last?.gapCenter
        while visited < count, game.phase == .running {
            AutoPlayer.play(&game)
            game.step()
            if let newest = game.rocks.last, newest.gapCenter != lastCenter {
                visit(newest)
                visited += 1
                lastCenter = newest.gapCenter
            }
        }
        XCTAssertGreaterThanOrEqual(visited, count, "Seed \(seed) crashed early")
    }
}

/// Plays through the same `pulse()` a person uses.
enum AutoPlayer {
    static func play(_ game: inout GameState) {
        let next = game.rocks.first { $0.right > Config.jellyX - Config.jellyRadius }
        let target = next?.gapCenter ?? GameState.startY
        if game.jellyY < target - 30, game.jellyVelocity <= 0 || game.jellyY < target - 60 {
            game.pulse()
        }
    }
}
