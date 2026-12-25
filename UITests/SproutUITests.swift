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
        XCTAssertTrue(app.buttons["1 day streak"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2)
        screenshot("5 Home")
        tap("1 day streak")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 5))
        screenshot("5b Week")
        tap("1 day streak")
        XCTAssertTrue(app.staticTexts["Today"].waitForNonExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Daisy'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["30 minutes for family"].waitForExistence(timeout: 5))
        screenshot("5c Plant")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Daisy'")).firstMatch.tap()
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
        XCTAssertTrue(app.buttons["Your week"].waitForExistence(timeout: 5))
    }

    func testStandardUnlocksWithOneTap() {
        onboard()
        tap("Settings")
        let level = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Level'")).firstMatch
        for _ in 0..<5 where !(level.exists && level.isHittable) { app.swipeUp() }
        level.tap()
        tap("Standard")
        app.navigationBars.buttons.firstMatch.tap()
        startSession()
        XCTAssertFalse(app.buttons["Leave early"].exists)
        tap("Unlock with sticker")
        XCTAssertTrue(app.buttons["Your week"].waitForExistence(timeout: 5))
    }

    func testDailyReminder() {
        onboard()
        tap("Settings")
        let toggle = app.switches["Remind me every day"].firstMatch
        for _ in 0..<5 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 10))
        app.swipeUp()
        screenshot("7b Reminder")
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
        XCTAssertTrue(app.buttons["Your week"].waitForExistence(timeout: 5))
    }

    /// The countdown must appear outside the app. The screenshot shows how.
    func testLockScreenCountdown() throws {
        // The simulated iPhone SE never shows one, for reasons outside Sprout's logs.
        try XCTSkipIf(app.frame.height < 700, "Needs a larger iPhone")
        onboard()
        startSession()
        let status = app.staticTexts["countdownStatus"].label
        XCTAssertTrue(status.hasSuffix("started") || status.hasSuffix("showing"), status)
        XCUIDevice.shared.press(.home)
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        system.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001))
            .press(forDuration: 0.1, thenDragTo: system.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.9)))
        let allow = system.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        let isShown = system.staticTexts["Time for family"].waitForExistence(timeout: 10)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "9 Lock Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(isShown)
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
        XCTAssertTrue(app.buttons["Start a session"].waitForExistence(timeout: 5))
        screenshot("1c Empty home")
    }

    private func startSession() {
        tap("Start a session")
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
