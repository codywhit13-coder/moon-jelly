import MoonJellyRules
import XCTest

final class ReefTests: XCTestCase {
    func testDifficultyRampsEvenlyThenStaysLevel() {
        XCTAssertEqual(Difficulty.speed(gapsPassed: 0), 128)
        XCTAssertEqual(Difficulty.speed(gapsPassed: 30), 159, accuracy: 1e-9)
        XCTAssertEqual(Difficulty.speed(gapsPassed: 60), 190)
        XCTAssertEqual(Difficulty.speed(gapsPassed: 500), 190)

        XCTAssertEqual(Difficulty.gapHeight(forGap: 0), 168)
        XCTAssertEqual(Difficulty.gapHeight(forGap: 30), 145, accuracy: 1e-9)
        XCTAssertEqual(Difficulty.gapHeight(forGap: 60), 122)
        XCTAssertEqual(Difficulty.gapHeight(forGap: 500), 122)
    }

    func testDriftStartsAfterTwentyGapsAndGrowsToItsLimit() {
        XCTAssertEqual(Difficulty.drift(forGap: 0), 0)
        XCTAssertEqual(Difficulty.drift(forGap: 20), 0)
        XCTAssertGreaterThan(Difficulty.drift(forGap: 21), 0)
        XCTAssertEqual(Difficulty.drift(forGap: 40), 12, accuracy: 1e-9)
        XCTAssertEqual(Difficulty.drift(forGap: 60), 24)
        XCTAssertEqual(Difficulty.drift(forGap: 500), 24)
    }

    func testOpeningsMoveOnlyWithinTheirDrift() {
        var reef = Reef(seed: 4)
        var lowest = 0.0
        var highest = 0.0
        while reef.gapsPassed < 80 {
            reef.step()
            for rock in reef.rocks {
                let offset = rock.gapCenter - rock.restingCenter
                XCTAssertLessThanOrEqual(abs(offset), rock.drift + 1e-9)
                lowest = min(lowest, offset)
                highest = max(highest, offset)
            }
        }
        XCTAssertLessThan(lowest, -20)
        XCTAssertGreaterThan(highest, 20)
    }

    func testGapsStayInBoundsCloseToTheLastOneAndEvenlySpaced() {
        for seed in 0..<100 as Range<UInt64> {
            var reef = Reef(seed: seed)
            var step = 0
            while reef.gapsPassed < 100 {
                reef.step()
                step += 1
                guard step.isMultiple(of: 10) else { continue }
                for rock in reef.rocks {
                    XCTAssertGreaterThanOrEqual(
                        rock.gapBottom, Config.floorHeight + Config.minRockLength - 1e-9)
                    XCTAssertLessThanOrEqual(
                        rock.gapTop, Config.playHeight - Config.minRockLength + 1e-9)
                }
                for (a, b) in zip(reef.rocks, reef.rocks.dropFirst()) {
                    XCTAssertEqual(b.number, a.number + 1)
                    XCTAssertEqual(b.left - a.left, Config.rockSpacing, accuracy: 1e-6)
                    // Holds even if both openings are at opposite ends of their drift.
                    let furthest = abs(a.restingCenter - b.restingCenter) + a.drift + b.drift
                    XCTAssertLessThanOrEqual(furthest, Config.maxGapShift + 1e-9)
                }
                XCTAssertGreaterThanOrEqual(reef.rocks.last?.left ?? 0, Config.playWidth)
            }
        }
    }

    func testEveryGapIsReachableAndTheRealGameAgrees() throws {
        let gaps = 120
        for seed in 0..<100 as Range<UInt64> {
            let taps = try XCTUnwrap(
                PathFinder.taps(seed: seed, gaps: gaps, margin: 4), "Seed \(seed) has an impossible gap")

            var game = GameState(seed: seed)
            for tap in taps.dropLast() {
                if tap { game.pulse() }
                for _ in 0..<PathFinder.stepsPerDecision { game.step() }
            }
            XCTAssertEqual(game.phase, .running, "Seed \(seed)")
            XCTAssertGreaterThanOrEqual(game.reef.gapsPassed, gaps)
            XCTAssertGreaterThanOrEqual(game.score, gaps)
            XCTAssertLessThanOrEqual(game.score, game.reef.gapsPassed * Config.closeGapPoints)
        }
    }

    func testRockCollisionShape() {
        let rock = Rock(left: 100, center: 300, gapHeight: 160)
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

    func testClearanceMeasuresFromTheEdgeOfTheJelly() {
        let rock = Rock(left: 100, center: 300, gapHeight: 160)
        XCTAssertEqual(rock.clearance(x: 129, y: 242, radius: 13), 9, accuracy: 1e-9)
        XCTAssertEqual(rock.clearance(x: 129, y: 358, radius: 13), 9, accuracy: 1e-9)
        XCTAssertEqual(rock.clearance(x: 129, y: 300, radius: 13), 67, accuracy: 1e-9)
    }
}
