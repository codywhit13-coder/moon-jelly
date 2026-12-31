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
        XCTAssertEqual(Rank.allCases.map(\.color), JellyColor.allCases.filter { !$0.isForSale })
        XCTAssertEqual(JellyColor.allCases.filter(\.isPremium).count, 8)
        XCTAssertEqual(JellyColor.allCases.filter(\.isForSale), [.midnight, .dragonfire, .koi, .kintsugi, .aurora])
        XCTAssertFalse(JellyColor.pearl.isPremium)
        XCTAssertTrue(JellyColor.tempest.isPremium)
    }

    func testPaidSkinsCannotBeWornUntilTheyAreTestedOrSold() {
        let testing = PlayerSettings(defaults: defaults, paidSkins: .test)
        testing.choose(.koi, best: 0)
        XCTAssertEqual(testing.color(best: 0), .koi)

        // No score unlocks one, and turning the test off takes it back.
        let settings = PlayerSettings(defaults: defaults)
        XCTAssertFalse(settings.isUnlocked(.koi, best: 5_000))
        XCTAssertEqual(settings.color(best: 10), .blue)
    }

    func testABoughtSkinIsKept() {
        let settings = PlayerSettings(defaults: defaults, paidSkins: .shop)
        settings.choose(.koi, best: 5_000)
        XCTAssertEqual(settings.color(best: 0), .turquoise, "not bought yet")

        settings.ownedSkins = [.koi, .aurora]
        settings.choose(.koi, best: 0)
        let reopened = PlayerSettings(defaults: defaults, paidSkins: .shop)
        XCTAssertEqual(reopened.color(best: 0), .koi)
        XCTAssertEqual(reopened.ownedSkins, [.koi, .aurora])
        XCTAssertFalse(reopened.isUnlocked(.midnight, best: 5_000))

        // A refund takes it back.
        reopened.ownedSkins = [.aurora]
        XCTAssertEqual(reopened.color(best: 10), .blue)

        // Earned skins cannot be slipped in.
        defaults.set(["eclipse", "nonsense", "koi"], forKey: "ownedSkins")
        XCTAssertEqual(reopened.ownedSkins, [.koi])
        XCTAssertFalse(reopened.isUnlocked(.eclipse, best: 0))
    }

    /// Apple never lets these names change, and the ones in App Store Connect must match them exactly.
    func testProductNames() {
        XCTAssertEqual(
            JellyColor.allCases.compactMap(\.productID),
            ["midnight", "dragonfire", "koi", "kintsugi", "aurora"].map { "com.codywhit13.moonjelly.skin." + $0 })
        XCTAssertEqual(JellyColor(productID: "com.codywhit13.moonjelly.skin.koi"), .koi)
        XCTAssertNil(JellyColor(productID: "com.codywhit13.moonjelly.skin.eclipse"), "It is earned, not sold.")
        XCTAssertNil(JellyColor(productID: "koi"))
    }

    func testPremiumSkinsAreNeverLent() {
        let settings = PlayerSettings(defaults: defaults)
        for color in [JellyColor.eclipse, .koi] {
            settings.startTrial(of: color)
            XCTAssertFalse(settings.isUnlocked(color, best: 0))
        }
        XCTAssertTrue(settings.isUnlocked(.eclipse, best: 200))
    }

    func testColorFollowsTheNewestRankUntilThePlayerChooses() {
        let settings = PlayerSettings(defaults: defaults)
        XCTAssertEqual(settings.color(best: 0), .turquoise)
        XCTAssertEqual(settings.color(best: 9), .turquoise)
        XCTAssertEqual(settings.color(best: 10), .blue)
        XCTAssertEqual(settings.color(best: 100), .pearl)
        XCTAssertEqual(settings.color(best: 200), .eclipse)

        settings.choose(.turquoise, best: 30)
        XCTAssertEqual(settings.color(best: 30), .turquoise)
        XCTAssertEqual(PlayerSettings(defaults: defaults).color(best: 60), .turquoise)

        // Going back to the newest color follows new ranks again.
        settings.choose(.violet, best: 60)
        XCTAssertEqual(settings.color(best: 60), .violet)
        XCTAssertEqual(settings.color(best: 75), .pink)
    }

    func testLockedColorsCannotBeWorn() {
        let settings = PlayerSettings(defaults: defaults)
        settings.choose(.pearl, best: 99)
        XCTAssertEqual(settings.color(best: 99), .pink)

        // Even if the saved data was changed.
        defaults.set("pearl", forKey: "jellyColor")
        XCTAssertEqual(settings.color(best: 12), .blue)
        defaults.set("nonsense", forKey: "jellyColor")
        XCTAssertEqual(settings.color(best: 12), .blue)
    }

    func testAColorCanBeTriedForADay() {
        let settings = PlayerSettings(defaults: defaults)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        settings.startTrial(of: .pearl, at: start)
        settings.choose(.pearl, best: 12, at: start)
        XCTAssertEqual(settings.color(best: 12, at: start + 86_399), .pearl)
        XCTAssertEqual(settings.trialEnd(of: .pearl, at: start), start + 86_400)
        XCTAssertNil(settings.trialEnd(of: .pink, at: start))

        // Then the jelly wears its newest earned color again.
        XCTAssertEqual(settings.color(best: 12, at: start + 86_400), .blue)
        XCTAssertFalse(settings.isUnlocked(.pearl, best: 12, at: start + 86_400))
        // Turning the clock back does not bring the trial back for longer.
        XCTAssertEqual(settings.color(best: 12, at: start - 60), .blue)

        // A second trial replaces the first.
        settings.startTrial(of: .pink, at: start)
        XCTAssertFalse(settings.isUnlocked(.pearl, best: 12, at: start))
        XCTAssertTrue(settings.isUnlocked(.pink, best: 12, at: start))
        // Earning the color keeps it.
        XCTAssertTrue(settings.isUnlocked(.pink, best: 75, at: start + 99_999_999))
    }

    func testReefStylesAreKeptOnceUnlocked() {
        let settings = PlayerSettings(defaults: defaults)
        XCTAssertEqual(settings.reef, .sunset)
        settings.choose(.kelp)
        XCTAssertEqual(settings.reef, .sunset, "still locked")

        settings.unlock(.kelp)
        settings.unlock(.candy)
        settings.choose(.kelp)
        let reopened = PlayerSettings(defaults: defaults)
        XCTAssertEqual(reopened.reef, .kelp)
        XCTAssertEqual(ReefStyle.allCases.filter { reopened.isUnlocked($0) }, [.sunset, .kelp, .candy])
        reopened.choose(.sunset)
        XCTAssertEqual(settings.reef, .sunset)

        // Even if the saved data was changed.
        defaults.set("moonlight", forKey: "reefStyle")
        XCTAssertEqual(settings.reef, .sunset)
    }
}
