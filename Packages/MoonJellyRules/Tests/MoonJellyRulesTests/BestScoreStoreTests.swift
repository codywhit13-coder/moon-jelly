import MoonJellyRules
import XCTest

final class BestScoreStoreTests: XCTestCase {
    func testOnlyABetterScoreIsSavedAndItSurvivesARestart() throws {
        let name = "BestScoreStoreTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        let store = BestScoreStore(defaults: defaults)
        XCTAssertEqual(store.best, 0)
        XCTAssertFalse(store.record(0))
        XCTAssertTrue(store.record(12))
        XCTAssertFalse(store.record(12))
        XCTAssertFalse(store.record(7))

        let reopened = BestScoreStore(defaults: try XCTUnwrap(UserDefaults(suiteName: name)))
        XCTAssertEqual(reopened.best, 12)
        XCTAssertTrue(reopened.record(13))
        XCTAssertEqual(store.best, 13)
    }
}
