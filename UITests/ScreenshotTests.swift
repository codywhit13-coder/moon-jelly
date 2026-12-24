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

        for (orientation, name) in orientations {
            XCUIDevice.shared.orientation = orientation
            let app = XCUIApplication()
            // Stands in for a best score saved by an earlier run.
            app.launchArguments = ["-bestScore", "12"]
            app.launch()
            let game = app.descendants(matching: .any)["game"].firstMatch
            XCTAssertTrue(game.waitForExistence(timeout: 20))
            saveScreenshot("\(name)-1-home")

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
            app.terminate()

            // Made-up entries that only exist in test builds.
            app.launchArguments += ["-sampleLeaderboard", "YES"]
            app.launch()
            app.buttons["Leaderboard"].firstMatch.tap()
            XCTAssertTrue(done.waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1)
            saveScreenshot("\(name)-6-leaderboard")
            app.terminate()

            // A simulated player keeps swimming, so there are rocks and points to see.
            app.launchArguments += ["-autoplay", "YES"]
            app.launch()
            XCTAssertTrue(game.waitForExistence(timeout: 20))
            for shot in 1...2 {
                Thread.sleep(forTimeInterval: 4)
                saveScreenshot("\(name)-4-swimming-\(shot)")
            }
            app.terminate()
        }
    }

    @MainActor
    private func saveScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
