import XCTest
@testable import MoonJellyRules

final class TimingAndLayoutTests: XCTestCase {
    func testFrameRateDoesNotChangeTheGame() {
        // One second of play at three frame rates, sampled after the same number of steps.
        let results = [30.0, 60.0, 144.0].map { framesPerSecond in
            var clock = StepClock()
            var game = GameState(seed: 5)
            game.pulse()
            var steps = 0
            while steps < 60 {
                for _ in 0..<clock.advance(by: 1 / framesPerSecond) where steps < 60 {
                    game.step()
                    steps += 1
                }
            }
            return game
        }
        XCTAssertEqual(results[0], results[1])
        XCTAssertEqual(results[1], results[2])
    }

    func testClockKeepsLeftoverTime() {
        var clock = StepClock()
        XCTAssertEqual(clock.advance(by: 1.0 / 200), 0)
        XCTAssertEqual(clock.advance(by: 1.0 / 200), 1)
        XCTAssertGreaterThan(clock.blend, 0)
        XCTAssertLessThan(clock.blend, 1)
    }

    func testLongStallDoesNotSkipAhead() {
        var clock = StepClock()
        XCTAssertLessThanOrEqual(clock.advance(by: 30), 12)
    }

    func testPlayAreaFitsAndIsCenteredOnEveryScreen() {
        let screens: [(Double, Double)] = [
            (375, 667), (393, 852), (440, 956), (820, 1180), (1180, 820), (1032, 1376), (1376, 1032),
        ]
        for (width, height) in screens {
            let layout = PlayAreaLayout(screenWidth: width, screenHeight: height)
            let playWidth = Config.playWidth * layout.scale
            let playHeight = Config.playHeight * layout.scale
            XCTAssertLessThanOrEqual(playWidth, width + 1e-6)
            XCTAssertLessThanOrEqual(playHeight, height + 1e-6)
            XCTAssertEqual(layout.originX * 2 + playWidth, width, accuracy: 1e-6)
            XCTAssertEqual(layout.originY * 2 + playHeight, height, accuracy: 1e-6)
            XCTAssertEqual(min(layout.sideMargin, layout.verticalMargin), 0, accuracy: 1e-6)
        }
    }
}
