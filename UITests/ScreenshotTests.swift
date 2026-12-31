import UIKit
import XCTest

/// Launches the app, taps, and saves screenshots for the size being tested.
final class ScreenshotTests: XCTestCase {
    /// No full-screen ad is due, and the reef looks the same every time.
    private let quiet = ["-runsSinceAd", "0", "-reefStyle", "sunset"]
    /// The longest wait for anything to happen, in seconds. Some test Macs are many times slower than a real device.
    private let patience = 40.0

    /// The system can end a paused app at any time. The first test by name, because a new simulator has no best score yet.
    @MainActor
    func testAPausedRunIsSaved() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = quiet
        app.launch()
        let ranks = app.buttons["ranks"].firstMatch
        XCTAssertTrue(ranks.waitForExistence(timeout: patience))
        XCTAssertFalse(ranks.label.contains("Best"), ranks.label)
        app.terminate()

        // The simulated player starts by itself, and needs a while for its first points on a slow Mac.
        app.launchArguments = quiet + ["-autoplay", "500"]
        app.launch()
        let pause = app.buttons["Pause"].firstMatch
        XCTAssertTrue(pause.waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 20)
        pause.tap()
        XCTAssertTrue(text("Paused", in: app).waitForExistence(timeout: patience))
        app.terminate()

        app.launchArguments = quiet
        app.launch()
        XCTAssertTrue(ranks.waitForExistence(timeout: patience))
        XCTAssertTrue(ranks.label.contains("Best"), ranks.label)
        app.terminate()
    }

    @MainActor
    func testPlayAndTakeScreenshots() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let orientations: [(UIDeviceOrientation, String)] =
            isPad ? [(.portrait, "portrait"), (.landscapeLeft, "landscape")] : [(.portrait, "portrait")]

        for (index, (orientation, name)) in orientations.enumerated() {
            XCUIDevice.shared.orientation = orientation
            let app = XCUIApplication()
            // Stands in for a best score saved by an earlier run.
            app.launchArguments = quiet + ["-bestScore", "12"]
            app.launch()
            let game = app.descendants(matching: .any)["game"].firstMatch
            XCTAssertTrue(game.waitForExistence(timeout: patience))
            // The tests and the app read the name from the same setting.
            let gameName = Bundle(for: Self.self).object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            XCTAssertFalse((gameName ?? "").isEmpty)
            XCTAssertEqual(app.descendants(matching: .any)["title"].firstMatch.label, gameName)
            checkThatTheContestIsHidden(in: app)
            XCTAssertFalse(text("Test banner ad", in: app).exists)
            saveScreenshot("\(name)-1-home")

            // The test devices have no Game Center account.
            app.buttons["Leaderboard"].firstMatch.tap()
            let done = app.buttons["Done"].firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: patience))
            let savedScores = NSPredicate(format: "label CONTAINS %@", "saved on this device")
            let note = app.staticTexts.matching(savedScores).firstMatch
            XCTAssertTrue(note.waitForExistence(timeout: patience), app.debugDescription)
            checkThatTheContestIsHidden(in: app)
            saveScreenshot("\(name)-5-signed-out")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))

            for _ in 0..<4 { game.tap() }
            saveScreenshot("\(name)-2-playing")

            // With no more taps the jelly sinks to the sea floor.
            Thread.sleep(forTimeInterval: 3)
            saveScreenshot("\(name)-3-crashed")
            XCTAssertEqual(app.state, .runningForeground)

            // Settings and Home can be reached after a run.
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(app.switches["Sound"].firstMatch.waitForExistence(timeout: patience))
            for page in ["Privacy policy", "Help and support"] {
                let link = app.descendants(matching: .any)[page].firstMatch
                XCTAssertTrue(link.exists, page)
                XCTAssertTrue(link.isHittable, page)
            }
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))
            // The button does the same as a tap on the water.
            let playAgain = app.buttons["Play again"].firstMatch
            playAgain.tap()
            XCTAssertTrue(playAgain.waitForNonExistence(timeout: patience))
            // With no more taps the jelly sinks again.
            XCTAssertTrue(playAgain.waitForExistence(timeout: patience))
            app.buttons["Home"].firstMatch.tap()
            XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: patience))
            app.terminate()

            enterTheContest(in: app, name: name)
            claimThePrize(in: app, name: name)

            // Made-up entries that only exist in test builds. This score unlocks everything but the premium skins.
            app.launchArguments = quiet + ["-bestScore", "120", "-sampleLeaderboard", "YES"]
            app.launch()
            app.buttons["Leaderboard"].firstMatch.tap()
            XCTAssertTrue(done.waitForExistence(timeout: patience))
            Thread.sleep(forTimeInterval: 1)
            saveScreenshot("\(name)-6-leaderboard")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))

            app.buttons["ranks"].firstMatch.tap()
            XCTAssertTrue(done.waitForExistence(timeout: patience))
            let tide = rankButton("Tide", in: app)
            tide.tap()
            let isChosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: tide)
            wait(for: [isChosen], timeout: patience)
            // Let the pressed look fade before the picture.
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertTrue(rankButton("Moon", in: app).isEnabled)
            XCTAssertFalse(rankButton("Tempest", in: app).isEnabled)
            saveScreenshot("\(name)-7-ranks")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))

            app.buttons["Settings"].firstMatch.tap()
            let sound = app.switches["Sound"].firstMatch
            XCTAssertTrue(sound.waitForExistence(timeout: patience))
            XCTAssertEqual(sound.value as? String, "1")
            sound.switches.firstMatch.tap()
            XCTAssertEqual(sound.value as? String, "0")
            saveScreenshot("\(name)-8-settings")
            app.terminate()

            // The choices are still there after a restart.
            app.launch()
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(sound.waitForExistence(timeout: patience))
            XCTAssertEqual(sound.value as? String, "0")
            sound.switches.firstMatch.tap()
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))
            saveScreenshot("\(name)-9-violet-home")
            app.terminate()

            // A simulated player keeps swimming, so there are rocks and points to see.
            app.launchArguments += ["-autoplay", "500"]
            app.launch()
            XCTAssertTrue(game.waitForExistence(timeout: patience))
            for shot in 1...2 {
                Thread.sleep(forTimeInterval: 4)
                saveScreenshot("\(name)-4-swimming-\(shot)")
            }

            // And in the middle of a run.
            app.buttons["Pause"].firstMatch.tap()
            // Pausing does nothing once the jelly has crashed, so a failure tells which screen was open.
            XCTAssertTrue(
                text("Paused", in: app).waitForExistence(timeout: patience),
                "\(name): \(game.label) \(app.buttons.allElementsBoundByIndex.map(\.label))")
            saveScreenshot("\(name)-11-paused")
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(sound.waitForExistence(timeout: patience))
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: patience))
            XCTAssertTrue(text("Paused", in: app).exists)
            app.buttons["Home"].firstMatch.tap()
            XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: patience))
            app.terminate()

            closeAnAd(in: app, name: name)
            unlockLooks(in: app, name: name, reef: index == 0 ? "Moonlight" : "Candy")

            // Swims to 10 points and sinks, which earns the second rank.
            guard index == 0 else { continue }
            app.launchArguments = quiet + ["-bestScore", "3", "-autoplay", "10"]
            app.launch()
            XCTAssertTrue(
                text("New rank: Ripple", in: app).waitForExistence(timeout: 120), app.debugDescription)
            saveScreenshot("\(name)-10-new-rank")
            app.terminate()
        }
    }

    /// A bought skin is worn at once, and is still there after a restart. No money moves: the app stands in for Apple.
    @MainActor
    func testBuyingASkin() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let app = XCUIApplication()
        let rounds: [(UIDeviceOrientation, String, String)] =
            isPad ? [(.portrait, "portrait", "Koi Pond"), (.landscapeLeft, "landscape", "Kintsugi")]
            : [(.portrait, "portrait", "Koi Pond")]
        for (orientation, name, skin) in rounds {
            XCUIDevice.shared.orientation = orientation
            app.launchArguments = quiet + ["-bestScore", "12", "-sampleShop", "open"]
            openSkins(in: app)
            let tile = self.tile("\(skin) jelly", in: app)
            XCTAssertEqual(tile.label, "\(skin) jelly. Locked. $2.99")
            tile.tap()
            let buy = app.buttons["Buy for $2.99"].firstMatch
            XCTAssertTrue(buy.waitForExistence(timeout: patience))
            XCTAssertTrue(buy.isHittable)
            saveScreenshot("\(name)-60-offer")

            buy.tap()
            XCTAssertTrue(text("It's yours to keep", in: app).waitForExistence(timeout: patience))
            let isWorn = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: tile)
            wait(for: [isWorn], timeout: patience)
            XCTAssertFalse(buy.exists)
            saveScreenshot("\(name)-62-bought")
            app.terminate()

            // It is worn after a restart, also when the shop cannot be reached.
            app.launchArguments = quiet + ["-bestScore", "12", "-sampleShop", "offline"]
            openSkins(in: app)
            XCTAssertTrue(app.staticTexts["\(skin) jelly, Sunset reef"].firstMatch.waitForExistence(timeout: patience))
            self.tile("Dragonfire jelly", in: app).tap()
            XCTAssertTrue(text("The shop can't be reached", in: app).waitForExistence(timeout: patience))
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Buy'")).count, 0)
            self.tile("Restore purchases", in: app).tap()
            XCTAssertTrue(text("Your skins are back", in: app).waitForExistence(timeout: patience))
            saveScreenshot("\(name)-63-restored")
            app.terminate()

            // With Apple's Ask to Buy, somebody has to approve it first.
            app.launchArguments = quiet + ["-bestScore", "12", "-sampleShop", "waiting"]
            openSkins(in: app)
            self.tile("Dragonfire jelly", in: app).tap()
            XCTAssertTrue(buy.waitForExistence(timeout: patience))
            buy.tap()
            XCTAssertTrue(text("needs approval first", in: app).waitForExistence(timeout: patience))
            XCTAssertFalse(self.tile("Dragonfire jelly", in: app).isSelected)
            saveScreenshot("\(name)-64-waiting")
            app.terminate()
        }
        // This empties the shop bag again, so the other tests start without it.
        app.launchArguments = quiet + ["-sampleShop", "open"]
        app.launch()
        app.terminate()
    }

    @MainActor
    private func openSkins(in app: XCUIApplication) {
        app.launch()
        app.buttons["Skins & themes"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForExistence(timeout: patience))
    }

    /// Scrolls to a choice on the Skins screen.
    @MainActor
    private func tile(_ label: String, in app: XCUIApplication) -> XCUIElement {
        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: patience), label)
        for _ in 0..<8 where !tile.isHittable { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
        return tile
    }

    /// Pictures of the real app for the App Store, which wants them from the largest iPhone and iPad.
    @MainActor
    func testStorePictures() throws {
        try XCTSkipIf(XCUIScreen.main.screenshot().image.size.height < 900, "The App Store does not need this size.")
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = quiet + ["-bestScore", "27"]
        app.launch()
        XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: patience))
        saveScreenshot("store-home")
        app.buttons["ranks"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        saveScreenshot("store-ranks")
        app.terminate()

        // A simulated player swims. Which moments look best is only known afterwards.
        for (skin, reef, place) in [("lime", "sunset", 0), ("koi", "moonlight", 1), ("dragonfire", "kelp", 2)] {
            app.launchArguments = [
                "-runsSinceAd", "0", "-bestScore", "60", "-ownedSkins", "(koi, dragonfire)", "-jellyColor", skin,
                "-reefStyle", reef, "-place", "\(place)", "-autoplay", "500",
            ]
            app.launch()
            Thread.sleep(forTimeInterval: 7)
            for shot in 1...4 {
                Thread.sleep(forTimeInterval: 1.3)
                saveScreenshot("store-play-\(skin)-\(shot)")
            }
            app.terminate()
        }

        // App Review wants to see where each skin is sold.
        app.launchArguments = quiet + ["-bestScore", "27", "-sampleShop", "open"]
        openSkins(in: app)
        for skin in ["Midnight Zone", "Dragonfire", "Koi Pond", "Kintsugi", "Northern Lights"] {
            tile("\(skin) jelly", in: app).tap()
            XCTAssertTrue(app.buttons["Buy for $2.99"].firstMatch.waitForExistence(timeout: patience), skin)
            Thread.sleep(forTimeInterval: 1)
            saveScreenshot("store-skin-\(skin.lowercased().replacingOccurrences(of: " ", with: "-"))")
        }
        app.terminate()
    }

    /// Every premium skin, in every place and reef style. Their pictures must really move.
    @MainActor
    func testPremiumSkinsAndPlaces() {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        let skins = [
            ("tempest", "Tempest"), ("leviathan", "Leviathan"), ("eclipse", "Eclipse"), ("midnight", "Midnight Zone"),
            ("dragonfire", "Dragonfire"), ("koi", "Koi Pond"), ("kintsugi", "Kintsugi"), ("aurora", "Northern Lights"),
        ]
        // The shop skins have to be bought.
        let bought = ["-ownedSkins", "(midnight, dragonfire, koi, kintsugi, aurora)"]
        app.launchArguments = quiet + bought + ["-bestScore", "200"]
        app.launch()
        app.buttons["Skins & themes"].firstMatch.tap()
        // The preview is between this button and the name of the look. The home screen also says "Skins & themes".
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: patience))
        // Ordinary colors stand still there, which also shows that the check below can tell.
        for name in ["Turquoise", "Violet", "Pink", "Pearl"] {
            let tile = app.buttons["\(name) jelly"].firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: patience), name)
            for _ in 0..<8 where !tile.isHittable { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
            tile.tap()
            let plain = app.staticTexts["\(name) jelly, Sunset reef"].firstMatch
            XCTAssertTrue(plain.waitForExistence(timeout: patience), name)
            Thread.sleep(forTimeInterval: 1)
            let still = picture(between: done, and: plain)
            Thread.sleep(forTimeInterval: 0.7)
            XCTAssertEqual(still, picture(between: done, and: plain), "\(name) moves.")
        }
        saveScreenshot("portrait-50-pearl-mirror")

        for (index, (_, name)) in skins.enumerated() {
            let tile = app.buttons["\(name) jelly"].firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: patience), name)
            for _ in 0..<8 where !tile.isHittable { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
            tile.tap()
            let caption = app.staticTexts["\(name) jelly, Sunset reef"].firstMatch
            XCTAssertTrue(caption.waitForExistence(timeout: patience), name)
            Thread.sleep(forTimeInterval: 1)
            let first = picture(between: done, and: caption)
            Thread.sleep(forTimeInterval: 0.7)
            XCTAssertNotEqual(first, picture(between: done, and: caption), "\(name) does not move.")
            if index.isMultiple(of: 3) { saveScreenshot("portrait-50-\(skins[index].0)-mirror") }
        }
        app.terminate()

        let reefs = ["sunset", "moonlight", "kelp", "candy"]
        for (index, (skin, _)) in skins.enumerated() {
            if isPad { XCUIDevice.shared.orientation = index.isMultiple(of: 2) ? .portrait : .landscapeLeft }
            // The first four show the sunset reef in every place.
            app.launchArguments = bought + [
                "-runsSinceAd", "0", "-bestScore", "200", "-jellyColor", skin, "-autoplay", "500",
                "-place", "\((index * 3 + index / 4) % 4)", "-reefStyle", index < 4 ? "sunset" : reefs[index % 4],
                "-ownedReefStyles", "(moonlight, kelp, candy)",
            ]
            app.launch()
            Thread.sleep(forTimeInterval: 6)
            saveScreenshot("portrait-51-\(skin)")
            app.terminate()
        }

        // The rewards for 50, 75 and 100 points.
        if isPad { XCUIDevice.shared.orientation = .portrait }
        for (index, color) in ["violet", "pink", "pearl"].enumerated() {
            app.launchArguments = [
                "-runsSinceAd", "0", "-bestScore", "200", "-jellyColor", color, "-autoplay", "500",
                "-place", "\(index)", "-reefStyle", "sunset",
            ]
            app.launch()
            Thread.sleep(forTimeInterval: 6)
            saveScreenshot("portrait-52-\(color)")
            app.terminate()
        }
    }

    /// The part of the screen between two texts, to see if anything in it moves.
    @MainActor
    private func picture(between top: XCUIElement, and bottom: XCUIElement) -> Data? {
        let image = XCUIScreen.main.screenshot().image
        let area = CGRect(
            x: bottom.frame.midX - 90, y: top.frame.maxY + 12, width: 180,
            height: bottom.frame.minY - top.frame.maxY - 24)
        XCTAssertGreaterThan(area.height, 60, "Nothing to look at between \(top.frame) and \(bottom.frame).")
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: area.size, format: format).pngData { _ in
            image.draw(at: CGPoint(x: -area.minX, y: -area.minY))
        }
    }

    /// `CONTEST` in `Support/Contest.xcconfig` is off. Only the made-up contest of these tests can be seen.
    @MainActor
    private func checkThatTheContestIsHidden(in app: XCUIApplication) {
        XCTAssertFalse(app.buttons["contest"].firstMatch.exists)
        let words = NSPredicate(format: "label MATCHES[c] %@", ".*(contest|cash|prize|official rules|\\$10).*")
        XCTAssertEqual(app.descendants(matching: .any).matching(words).count, 0, app.debugDescription)
    }

    /// Goes through the contest's screens with made-up players, before and after its launch.
    @MainActor
    private func enterTheContest(in app: XCUIApplication, name: String) {
        app.launchArguments = quiet + ["-bestScore", "12", "-sampleContest", "practice"]
        app.launch()
        saveScreenshot("\(name)-20-countdown")
        app.buttons["Official rules"].firstMatch.tap()
        XCTAssertTrue(text("Apple is not a sponsor", in: app).waitForExistence(timeout: patience))
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForNonExistence(timeout: patience))
        app.buttons["contest"].firstMatch.tap()
        XCTAssertTrue(text("Practice scores", in: app).waitForExistence(timeout: patience))
        saveScreenshot("\(name)-21-practice")

        app.buttons["Enter for free"].firstMatch.tap()
        let enter = app.buttons["Enter the contest"].firstMatch
        XCTAssertTrue(enter.waitForExistence(timeout: patience))
        XCTAssertFalse(enter.isEnabled)
        XCTAssertEqual(app.textFields.count, 0, "Entering never asks for anything to be typed.")
        let playerName = app.staticTexts["contestName"].firstMatch
        let firstName = playerName.label
        app.buttons["Pick another name"].firstMatch.tap()
        XCTAssertNotEqual(playerName.label, firstName)
        turnOn("I agree", in: app)
        saveScreenshot("\(name)-22-entry")
        submit(enter)
        XCTAssertTrue(app.buttons["Leave the contest"].firstMatch.waitForExistence(timeout: patience))
        saveScreenshot("\(name)-23-my-entry")
        app.buttons["Official rules and eligibility"].firstMatch.tap()
        XCTAssertTrue(text("Free to enter", in: app).waitForExistence(timeout: patience))
        saveScreenshot("\(name)-24-rules")
        app.terminate()

        app.launchArguments = quiet + ["-bestScore", "12", "-sampleContest", "entered"]
        app.launch()
        app.buttons["contest"].firstMatch.tap()
        XCTAssertTrue(text("Playing as", in: app).waitForExistence(timeout: patience))
        saveScreenshot("\(name)-25-contest")
        let winners = text("Weekly winners", in: app)
        for _ in 0..<6 where !winners.exists || !winners.isHittable { app.swipeUp() }
        app.swipeUp()
        XCTAssertTrue(winners.exists)
        saveScreenshot("\(name)-26-winners")
        app.terminate()
    }

    /// Taps the button of a form. It turns on a moment after the last letter, and on iPad the whole form slides up to
    /// make room for the keyboard, so a tap that comes too early would miss it.
    @MainActor
    private func submit(_ button: XCUIElement) {
        let isEnabled = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: button)
        wait(for: [isEnabled], timeout: patience)
        var last = CGRect.null
        for _ in 0..<20 where button.frame != last {
            last = button.frame
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertEqual(button.frame, last, "The button does not stand still.")
        XCTAssertTrue(button.isHittable)
        button.tap()
    }

    /// The winner claims the prize.
    @MainActor
    private func claimThePrize(in app: XCUIApplication, name: String) {
        app.launchArguments = quiet + ["-bestScore", "12", "-sampleContest", "won"]
        app.launch()
        saveScreenshot("\(name)-27-won")
        app.buttons["contest"].firstMatch.tap()
        let prize = app.buttons["prize"].firstMatch
        XCTAssertTrue(prize.waitForExistence(timeout: patience))
        saveScreenshot("\(name)-28-prize")
        prize.tap()
        let send = app.buttons["Send me a code"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: patience))
        turnOn("I'm 18 or older", in: app)
        XCTAssertFalse(send.isEnabled)
        saveScreenshot("\(name)-29-claim")
        let email = app.textFields["Email address"].firstMatch
        email.tap()
        email.typeText("parent@example.com\n")
        submit(send)
        let code = app.textFields["Code"].firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: patience))
        code.tap()
        // On the screen, as a winner does. Typed text comes in as if from a plugged-in keyboard, which behaves differently.
        XCTAssertTrue(app.keys["1"].firstMatch.waitForExistence(timeout: patience))
        for digit in 1...6 { app.keys["\(digit)"].firstMatch.tap() }
        let isTyped = expectation(for: NSPredicate(format: "value == %@", "123456"), evaluatedWith: code)
        wait(for: [isTyped], timeout: patience)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: patience), "The keyboard must close by itself.")
        saveScreenshot("\(name)-30-code")
        let claim = app.buttons["Claim the prize"].firstMatch
        submit(claim)
        saveScreenshot("\(name)-30-tapped")
        XCTAssertTrue(text("The prize is claimed", in: app).waitForExistence(timeout: patience))
        saveScreenshot("\(name)-31-claimed")
        app.terminate()
    }

    /// The banner keeps out of the way, and a full-screen ad only comes after a run.
    @MainActor
    private func closeAnAd(in app: XCUIApplication, name: String) {
        // An ad is due after the next run.
        app.launchArguments = [
            "-bestScore", "12", "-finishedRuns", "9", "-runsSinceAd", "9", "-firstOpened", "1", "-lastAd", "1",
            "-reefStyle", "sunset", "-sampleAds", "test",
        ]
        app.launch()
        let home = text("Tap to swim", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: patience))
        let banner = text("Test banner ad", in: app)
        XCTAssertTrue(banner.exists)
        for title in ["ranks", "Leaderboard", "Skins & themes", "Settings"] {
            let button = app.buttons[title].firstMatch
            XCTAssertTrue(button.isHittable, title)
            XCTAssertLessThan(button.frame.maxY, banner.frame.midY - 25, title)
        }
        banner.tap()
        // The menu takes a moment to go away, so looking at once would miss it.
        XCTAssertFalse(home.waitForNonExistence(timeout: 4), "A tap on the banner must not start a run.")

        app.descendants(matching: .any)["game"].firstMatch.tap()
        XCTAssertTrue(home.waitForNonExistence(timeout: patience))
        XCTAssertFalse(banner.exists)
        // With no more taps the jelly sinks, and the ad opens after a moment.
        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: patience), app.debugDescription)
        saveScreenshot("\(name)-40-ad")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: patience))
        let playAgain = app.buttons["Play again"].firstMatch
        XCTAssertTrue(playAgain.isHittable)
        saveScreenshot("\(name)-41-after-ad")
        playAgain.tap()
        XCTAssertTrue(playAgain.waitForNonExistence(timeout: patience))
        app.terminate()
    }

    /// Looks are earned only by watching a whole ad.
    @MainActor
    private func unlockLooks(in app: XCUIApplication, name: String, reef: String) {
        app.launchArguments = ["-bestScore", "12", "-runsSinceAd", "0", "-sampleAds", "test"]
        app.launch()
        app.buttons["Skins & themes"].firstMatch.tap()
        let watch = app.buttons["Watch an ad"].firstMatch
        for look in ["Pearl jelly", "\(reef) reef"] {
            let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", look)).firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: patience))
            for _ in 0..<8 where !tile.isHittable { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
            tile.tap()
            // Trying a color lasts a day, so a second visit may find it unlocked.
            guard !tile.isSelected else { continue }
            XCTAssertTrue(watch.isHittable, "The button stays in view while the choices scroll.")
            saveScreenshot("\(name)-42-\(look.prefix(5).lowercased())-locked")
            watch.tap()
            app.buttons["Skip without the reward"].firstMatch.tap()
            XCTAssertTrue(watch.waitForExistence(timeout: patience), "Skipping the ad must not unlock anything.")
            XCTAssertFalse(tile.isSelected)

            watch.tap()
            let reward = app.buttons["Get my reward"].firstMatch
            XCTAssertTrue(reward.waitForExistence(timeout: patience))
            saveScreenshot("\(name)-43-reward")
            reward.tap()
            let isWorn = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: tile)
            wait(for: [isWorn], timeout: patience)
        }
        saveScreenshot("\(name)-44-skins")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForNonExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 0.5)
        saveScreenshot("\(name)-45-home")
        app.terminate()

        // The style is still there after a restart, in a run too.
        app.launchArguments += ["-autoplay", "500"]
        app.launch()
        Thread.sleep(forTimeInterval: 6)
        saveScreenshot("\(name)-46-swimming")
        app.terminate()

        // Without an ad, nothing waits or breaks.
        app.launchArguments = ["-bestScore", "12", "-runsSinceAd", "9", "-finishedRuns", "9", "-noAds", "YES", "-sampleAds", "test"]
        app.launch()
        XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: patience))
        XCTAssertFalse(text("Test banner ad", in: app).exists)
        app.buttons["Skins & themes"].firstMatch.tap()
        let pink = app.buttons["Pink jelly. Locked"].firstMatch
        XCTAssertTrue(pink.waitForExistence(timeout: patience))
        pink.tap()
        XCTAssertTrue(text("No ad is ready", in: app).waitForExistence(timeout: patience))
        XCTAssertFalse(watch.isEnabled)
        app.terminate()
    }

    @MainActor
    private func turnOn(_ words: String, in app: XCUIApplication) {
        app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
            .switches.firstMatch.tap()
    }

    @MainActor
    private func text(_ words: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    @MainActor
    private func rankButton(_ rank: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", rank)).firstMatch
    }

    @MainActor
    private func saveScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
