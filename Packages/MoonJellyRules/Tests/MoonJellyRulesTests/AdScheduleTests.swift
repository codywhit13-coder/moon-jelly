import MoonJellyRules
import XCTest

final class AdScheduleTests: XCTestCase {
    private let suiteName = "AdScheduleTests"
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func schedule(at seconds: Double = 0) -> AdSchedule {
        AdSchedule(defaults: defaults, now: start + seconds)
    }

    private func finish(_ runs: Int, of ads: AdSchedule) {
        for _ in 0..<runs { ads.finishRun() }
    }

    func testTheFirstFiveRunsHaveNoAds() {
        let ads = schedule()
        for run in 1...5 {
            ads.finishRun()
            XCTAssertFalse(ads.canShowAd(at: start + 9_999), "run \(run)")
        }
        ads.finishRun()
        XCTAssertTrue(ads.canShowAd(at: start + 9_999))
    }

    func testTheFirstTwoMinutesHaveNoAds() {
        finish(50, of: schedule())
        // Opening the game again does not start the two minutes again.
        let later = schedule(at: 100)
        XCTAssertFalse(later.canShowAd(at: start + 119))
        XCTAssertTrue(later.canShowAd(at: start + 120))
    }

    func testAnAdNeedsFiveRunsAndThreeMinutesSinceTheLastOne() {
        let ads = schedule()
        finish(6, of: ads)
        ads.showedAd(at: start + 1_000)
        XCTAssertFalse(ads.canShowAd(at: start + 9_999))

        finish(4, of: ads)
        XCTAssertFalse(ads.canShowAd(at: start + 9_999), "only four runs")
        finish(1, of: ads)
        XCTAssertFalse(ads.canShowAd(at: start + 1_179), "too soon")
        XCTAssertTrue(ads.canShowAd(at: start + 1_180))
        // The limits last when the game is closed.
        XCTAssertFalse(schedule(at: 1_100).canShowAd(at: start + 1_179))
    }

    /// Plays for hours at random speeds and checks the rules between every pair of ads.
    func testNoRunOfLuckBreaksTheLimits() {
        var random = SystemRandomNumberGenerator()
        let ads = schedule()
        var now = 0.0
        var run = 0
        var last: (run: Int, time: Double)?
        for _ in 0..<5_000 {
            now += .random(in: 1...120, using: &random)
            run += 1
            ads.finishRun()
            guard ads.canShowAd(at: start + now) else { continue }
            XCTAssertGreaterThan(run, 5)
            XCTAssertGreaterThanOrEqual(now, 120)
            if let last {
                XCTAssertGreaterThanOrEqual(run - last.run, 5)
                XCTAssertGreaterThanOrEqual(now - last.time, 180 - 0.001)
            }
            last = (run, now)
            ads.showedAd(at: start + now)
        }
        XCTAssertNotNil(last)
    }

    func testAWrongClockDoesNotStopAdsForever() {
        let ads = schedule()
        finish(6, of: ads)
        ads.showedAd(at: start + 99_999_999)
        finish(5, of: ads)
        XCTAssertTrue(ads.canShowAd(at: start + 500))
    }
}
