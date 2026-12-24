import MoonJellyRules
import XCTest

final class PlayerSettingsTests: XCTestCase {
    private let suiteName = "PlayerSettingsTests"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testSoundAndVibrationStartOnAndAreSaved() {
        let settings = PlayerSettings(defaults: defaults)
        XCTAssertTrue(settings.isSoundOn)
        XCTAssertTrue(settings.isVibrationOn)

        settings.isSoundOn = false
        let reopened = PlayerSettings(defaults: defaults)
        XCTAssertFalse(reopened.isSoundOn)
        XCTAssertTrue(reopened.isVibrationOn)
        reopened.isSoundOn = true
        XCTAssertTrue(settings.isSoundOn)
    }

    func testEveryRankUnlocksItsOwnColor() {
        XCTAssertEqual(Rank.allCases.map(\.color), JellyColor.allCases)
    }

    func testColorFollowsTheNewestRankUntilThePlayerChooses() {
        let settings = PlayerSettings(defaults: defaults)
        XCTAssertEqual(settings.color(best: 0), .turquoise)
        XCTAssertEqual(settings.color(best: 9), .turquoise)
        XCTAssertEqual(settings.color(best: 10), .blue)
        XCTAssertEqual(settings.color(best: 200), .pearl)

        settings.choose(.turquoise, best: 30)
        XCTAssertEqual(settings.color(best: 30), .turquoise)
        XCTAssertEqual(PlayerSettings(defaults: defaults).color(best: 60), .turquoise)

        // Going back to the newest color follows new ranks again.
        settings.choose(.violet, best: 60)
        XCTAssertEqual(settings.color(best: 60), .violet)
        XCTAssertEqual(settings.color(best: 100), .pink)
    }

    func testLockedColorsCannotBeWorn() {
        let settings = PlayerSettings(defaults: defaults)
        settings.choose(.pearl, best: 199)
        XCTAssertEqual(settings.color(best: 199), .pink)

        // Even if the saved data was changed.
        defaults.set("pearl", forKey: "jellyColor")
        XCTAssertEqual(settings.color(best: 12), .blue)
        defaults.set("nonsense", forKey: "jellyColor")
        XCTAssertEqual(settings.color(best: 12), .blue)
    }
}
