import UIKit
import XCTest

/// Launches the app, taps, and saves screenshots for the size being tested.
final class ScreenshotTests: XCTestCase {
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
            app.launchArguments = ["-bestScore", "12"]
            app.launch()
            let game = app.descendants(matching: .any)["game"].firstMatch
            XCTAssertTrue(game.waitForExistence(timeout: 20))
            // The tests and the app read the name from the same setting.
            let gameName = Bundle(for: Self.self).object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            XCTAssertFalse((gameName ?? "").isEmpty)
            XCTAssertEqual(app.descendants(matching: .any)["title"].firstMatch.label, gameName)
            XCTAssertTrue(app.buttons["contest"].firstMatch.exists)
            saveScreenshot("\(name)-1-home")

            app.buttons["Official rules"].firstMatch.tap()
            XCTAssertTrue(text("Apple is not a sponsor", in: app).waitForExistence(timeout: 10))
            app.buttons["Done"].firstMatch.tap()
            XCTAssertTrue(app.buttons["Done"].firstMatch.waitForNonExistence(timeout: 10))

            // The test devices have no Game Center account.
            app.buttons["Leaderboard"].firstMatch.tap()
            let done = app.buttons["Done"].firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 10))
            let savedScores = NSPredicate(format: "label CONTAINS %@", "saved on this device")
            let note = app.staticTexts.matching(savedScores).firstMatch
            XCTAssertTrue(note.waitForExistence(timeout: 30), app.debugDescription)
            saveScreenshot("\(name)-5-signed-out")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))

            for _ in 0..<4 { game.tap() }
            saveScreenshot("\(name)-2-playing")

            // With no more taps the jelly sinks to the sea floor.
            Thread.sleep(forTimeInterval: 3)
            saveScreenshot("\(name)-3-crashed")
            XCTAssertEqual(app.state, .runningForeground)

            // Settings and Home can be reached after a run.
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(app.switches["Sound"].firstMatch.waitForExistence(timeout: 10))
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))
            // The button does the same as a tap on the water.
            let playAgain = app.buttons["Play again"].firstMatch
            playAgain.tap()
            XCTAssertTrue(playAgain.waitForNonExistence(timeout: 5))
            // With no more taps the jelly sinks again.
            XCTAssertTrue(playAgain.waitForExistence(timeout: 10))
            app.buttons["Home"].firstMatch.tap()
            XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: 10))
            app.terminate()

            enterTheContest(in: app, name: name)
            claimThePrize(in: app, name: name)

            // Made-up entries that only exist in test builds. This score unlocks every color but the last.
            app.launchArguments = ["-bestScore", "120", "-sampleLeaderboard", "YES"]
            app.launch()
            app.buttons["Leaderboard"].firstMatch.tap()
            XCTAssertTrue(done.waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1)
            saveScreenshot("\(name)-6-leaderboard")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))

            app.buttons["ranks"].firstMatch.tap()
            XCTAssertTrue(done.waitForExistence(timeout: 10))
            let tide = rankButton("Tide", in: app)
            tide.tap()
            let isChosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: tide)
            wait(for: [isChosen], timeout: 5)
            // Let the pressed look fade before the picture.
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertFalse(rankButton("Moon", in: app).isEnabled)
            saveScreenshot("\(name)-7-ranks")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))

            app.buttons["Settings"].firstMatch.tap()
            let sound = app.switches["Sound"].firstMatch
            XCTAssertTrue(sound.waitForExistence(timeout: 10))
            XCTAssertEqual(sound.value as? String, "1")
            sound.switches.firstMatch.tap()
            XCTAssertEqual(sound.value as? String, "0")
            saveScreenshot("\(name)-8-settings")
            app.terminate()

            // The choices are still there after a restart.
            app.launch()
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(sound.waitForExistence(timeout: 10))
            XCTAssertEqual(sound.value as? String, "0")
            sound.switches.firstMatch.tap()
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))
            saveScreenshot("\(name)-9-violet-home")
            app.terminate()

            // A simulated player keeps swimming, so there are rocks and points to see.
            app.launchArguments += ["-autoplay", "500"]
            app.launch()
            XCTAssertTrue(game.waitForExistence(timeout: 20))
            for shot in 1...2 {
                Thread.sleep(forTimeInterval: 4)
                saveScreenshot("\(name)-4-swimming-\(shot)")
            }

            // And in the middle of a run.
            app.buttons["Pause"].firstMatch.tap()
            XCTAssertTrue(text("Paused", in: app).waitForExistence(timeout: 10))
            saveScreenshot("\(name)-11-paused")
            app.buttons["Settings"].firstMatch.tap()
            XCTAssertTrue(sound.waitForExistence(timeout: 10))
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 10))
            XCTAssertTrue(text("Paused", in: app).exists)
            app.buttons["Home"].firstMatch.tap()
            XCTAssertTrue(text("Tap to swim", in: app).waitForExistence(timeout: 10))
            app.terminate()

            // Swims to 10 points and sinks, which earns the second rank.
            guard index == 0 else { continue }
            app.launchArguments = ["-bestScore", "3", "-autoplay", "10"]
            app.launch()
            XCTAssertTrue(
                text("New rank: Ripple", in: app).waitForExistence(timeout: 120), app.debugDescription)
            saveScreenshot("\(name)-10-new-rank")
            app.terminate()
        }
    }

    /// Goes through the contest's screens with made-up players, before and after its launch.
    @MainActor
    private func enterTheContest(in app: XCUIApplication, name: String) {
        app.launchArguments = ["-bestScore", "12", "-sampleContest", "practice"]
        app.launch()
        saveScreenshot("\(name)-20-countdown")
        app.buttons["contest"].firstMatch.tap()
        XCTAssertTrue(text("Practice scores", in: app).waitForExistence(timeout: 10))
        saveScreenshot("\(name)-21-practice")

        app.buttons["Enter for free"].firstMatch.tap()
        let enter = app.buttons["Enter the contest"].firstMatch
        XCTAssertTrue(enter.waitForExistence(timeout: 10))
        XCTAssertFalse(enter.isEnabled)
        XCTAssertEqual(app.textFields.count, 0, "Children are never asked to type anything.")
        let playerName = app.staticTexts["contestName"].firstMatch
        let firstName = playerName.label
        app.buttons["Pick another name"].firstMatch.tap()
        XCTAssertNotEqual(playerName.label, firstName)
        for words in ["I'm 18 or older, or my parent", "I agree"] { turnOn(words, in: app) }
        saveScreenshot("\(name)-22-entry")
        XCTAssertTrue(enter.isEnabled)
        enter.tap()
        XCTAssertTrue(app.buttons["Leave the contest"].firstMatch.waitForExistence(timeout: 10))
        saveScreenshot("\(name)-23-my-entry")
        app.buttons["Official rules and eligibility"].firstMatch.tap()
        XCTAssertTrue(text("Free to enter", in: app).waitForExistence(timeout: 10))
        saveScreenshot("\(name)-24-rules")
        app.terminate()

        app.launchArguments = ["-bestScore", "12", "-sampleContest", "entered"]
        app.launch()
        app.buttons["contest"].firstMatch.tap()
        XCTAssertTrue(text("Playing as", in: app).waitForExistence(timeout: 10))
        saveScreenshot("\(name)-25-contest")
        let winners = text("Weekly winners", in: app)
        for _ in 0..<6 where !winners.exists || !winners.isHittable { app.swipeUp() }
        app.swipeUp()
        XCTAssertTrue(winners.exists)
        saveScreenshot("\(name)-26-winners")
        app.terminate()
    }

    /// The winner's parent claims the prize.
    @MainActor
    private func claimThePrize(in app: XCUIApplication, name: String) {
        app.launchArguments = ["-bestScore", "12", "-sampleContest", "won"]
        app.launch()
        saveScreenshot("\(name)-27-won")
        app.buttons["contest"].firstMatch.tap()
        let prize = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "You won")).firstMatch
        XCTAssertTrue(prize.waitForExistence(timeout: 10))
        saveScreenshot("\(name)-28-prize")
        prize.tap()
        let send = app.buttons["Send me a code"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        turnOn("I'm 18 or older, and", in: app)
        XCTAssertFalse(send.isEnabled)
        saveScreenshot("\(name)-29-claim")
        let email = app.textFields["Parent or guardian's email"].firstMatch
        email.tap()
        email.typeText("parent@example.com\n")
        XCTAssertTrue(send.isEnabled)
        send.tap()
        let code = app.textFields["Code"].firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        code.tap()
        code.typeText("123456")
        saveScreenshot("\(name)-30-code")
        app.buttons["Claim the prize"].firstMatch.tap()
        XCTAssertTrue(text("The prize is claimed", in: app).waitForExistence(timeout: 10))
        saveScreenshot("\(name)-31-claimed")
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
