import XCTest

/// Drives the simulated build. This checks the screens and session rules, not
/// NFC or Screen Time, which need a real iPhone.
final class SproutUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-resetSimulation", "-stillImages"]
        // The notification prompt belongs to the system, not the app.
        addUIInterruptionMonitor(withDescription: "Notifications") { alert in
            alert.buttons["Allow"].tap()
            return true
        }
        app.launch()
    }

    func testCoreJourney() {
        onboard()
        startSession()

        // A second tap must not end the session.
        tap("Tap sticker")
        XCTAssertTrue(app.alerts.staticTexts["Your session is still going. Tapping again does not end it."]
            .waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()
        XCTAssertTrue(sessionTitle.exists)

        // The session survives the app being killed.
        app.terminate()
        app.launchArguments = ["-stillImages"]
        app.launch()
        XCTAssertTrue(sessionTitle.waitForExistence(timeout: 10))

        for index in 0..<6 where sessionTitle.exists {
            tap("Skip ahead 5 minutes")
            if index == 3 {
                app.swipeDown()
                screenshot("3b Growing")
            }
        }
        XCTAssertTrue(app.staticTexts["You grew a daisy"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2)
        screenshot("4 Complete")
        tap("Add to my garden")
        XCTAssertTrue(app.staticTexts["1 day streak"].waitForExistence(timeout: 5))
        screenshot("5 Home")
        tap("Progress")
        XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 5))
        screenshot("8 Progress")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Settings")
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        tap("Add apps")
        let toggle = app.switches["Social"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        tap("Done")
        XCTAssertTrue(app.buttons["1 always blocked"].waitForExistence(timeout: 5))
        screenshot("7 Settings")
    }

    func testEarlyExit() {
        onboard()
        startSession()
        tap("Leave early")
        tap("Scan sticker")
        let reason = app.descendants(matching: .any)["reason"].firstMatch
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        reason.tap()
        reason.typeText("Picking someone up")
        tap("Continue")
        let waiting = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Breathe'")).firstMatch
        XCTAssertTrue(waiting.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["End session"].exists)
        screenshot("6 Cooling off")
        tap("Close")
        tap("Skip ahead 5 minutes")
        tap("Leave early")
        tap("End session")
        XCTAssertTrue(app.staticTexts["Your week"].waitForExistence(timeout: 5))
    }

    func testEmergencyRelease() {
        onboard()
        startSession()
        tap("Emergency release")
        let word = app.textFields["emergencyWord"]
        XCTAssertTrue(word.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Unblock everything"].isEnabled)
        word.tap()
        word.typeText("RELEASE")
        tap("Unblock everything")
        XCTAssertTrue(app.staticTexts["Your week"].waitForExistence(timeout: 5))
    }

    // MARK: Steps

    private func onboard() {
        XCTAssertTrue(app.staticTexts["Simulated: no apps are blocked"].waitForExistence(timeout: 10))
        screenshot("1 Welcome")
        tap("Get started")
        tap("Continue")
        // Interruption monitors run on the next interaction. This one is harmless.
        if !app.buttons["Scan sticker"].waitForExistence(timeout: 3) { app.swipeUp() }
        tap("Scan sticker")
        tap("Continue")
        tap("Choose apps")
        for name in ["Phone", "Messages"] {
            let toggle = app.switches[name].firstMatch
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            // The row is one element. The control itself is at its right edge.
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        tap("Done")
        XCTAssertTrue(app.buttons["2 apps allowed"].waitForExistence(timeout: 5))
        tap("Continue")
        tap("Test sticker")
        XCTAssertTrue(app.buttons["Sticker works"].waitForExistence(timeout: 5))
        tap("Test blocking")
        XCTAssertTrue(app.staticTexts["Blocking is on"].waitForExistence(timeout: 5))
        screenshot("1b Setup")
        tap("Finish setup")
        XCTAssertTrue(app.buttons["Tap your sticker"].waitForExistence(timeout: 5))
        screenshot("1c Empty home")
    }

    private func startSession() {
        tap("Tap your sticker")
        let start = app.buttons["startSession"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        tap("Family")
        screenshot("2 Duration")
        start.tap()
        XCTAssertTrue(sessionTitle.waitForExistence(timeout: 5))
        screenshot("3 Active")
    }

    private var sessionTitle: XCUIElement { app.staticTexts["sessionTitle"] }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No button named \(name)", file: file, line: line)
        button.tap()
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
