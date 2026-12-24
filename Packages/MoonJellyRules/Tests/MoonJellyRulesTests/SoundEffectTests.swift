import MoonJellyRules
import XCTest

final class SoundEffectTests: XCTestCase {
    func testSoundsAreShortCleanAndNeverTooLoud() throws {
        for effect in SoundEffect.allCases {
            let samples = effect.samples(sampleRate: 44_100)
            XCTAssertGreaterThan(samples.count, 4_000, "\(effect)")
            XCTAssertLessThan(samples.count, 22_050, "\(effect) lasts longer than half a second")

            let loudest = samples.map(abs).max() ?? 0
            XCTAssertGreaterThan(loudest, 0.05, "\(effect) is too quiet")
            XCTAssertLessThan(loudest, 0.7, "\(effect) is too loud")

            // A sound that starts or stops suddenly makes a click.
            XCTAssertLessThan(abs(try XCTUnwrap(samples.first)), 0.01, "\(effect)")
            XCTAssertLessThan(abs(try XCTUnwrap(samples.last)), 0.01, "\(effect)")
        }
    }
}
