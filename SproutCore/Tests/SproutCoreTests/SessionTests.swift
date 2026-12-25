import XCTest
@testable import SproutCore

final class SessionTests: XCTestCase {
    let clock = FakeClock()

    func testStartsWithoutTheStickerButUnlocksOnlyWithIt() throws {
        let clock = FakeClock()
        var empty = SproutState()
        XCTAssertEqual(empty.requestStart(now: clock.now()), .unknownTag)

        var state = try SproutState.ready(commitment: .standard, now: clock.now())
        guard case .readyToStart(let permit) = state.requestStart(now: clock.now()) else { return XCTFail("no permit") }
        _ = try state.start(permit, duration: 30 * minute, now: clock.now())
        try state.requestExit(now: clock.now())
        assertThrows(.exitNotReady, try state.confirmExit(now: clock.now()))
        XCTAssertEqual(state.handleScan(tagID: "other", now: clock.now()), .unknownTag)
        assertThrows(.exitNotReady, try state.confirmExit(now: clock.now()))
        XCTAssertEqual(state.handleScan(tagID: "tag", now: clock.now()), .exitScanAccepted)
        XCTAssertEqual(try state.confirmExit(now: clock.now()).outcome, .endedEarly)
    }

    func testUnknownTagCannotStart() throws {
        var state = try SproutState.ready(now: clock.now())
        XCTAssertEqual(state.handleScan(tagID: "other", now: clock.now()), .unknownTag)
    }

    func testSecondTapNeverEndsSession() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 30, now: clock.now())
        let session = state.activeSession
        for _ in 0..<5 {
            clock.advance(1)
            XCTAssertEqual(state.handleScan(tagID: "tag", now: clock.now()), .sessionActive)
            XCTAssertEqual(state.requestStart(now: clock.now()), .sessionActive)
        }
        XCTAssertEqual(state.activeSession, session)
    }

    func testStartIsIdempotentAndCannotChangeDuration() throws {
        var state = try SproutState.ready(now: clock.now())
        guard case .readyToStart(let permit) = state.handleScan(tagID: "tag", now: clock.now()) else { return XCTFail() }
        let first = try state.start(permit, duration: 60 * minute, now: clock.now())
        let second = try state.start(permit, duration: 15 * minute, now: clock.now())
        XCTAssertTrue(first.isNew)
        XCTAssertFalse(second.isNew)
        XCTAssertEqual(second.session, first.session)
    }

    func testDurationLimits() throws {
        var state = try SproutState.ready(now: clock.now())
        assertThrows(.invalidDuration, try state.tapAndStart(minutes: 14, now: clock.now()))
        assertThrows(.invalidDuration, try state.tapAndStart(minutes: 721, now: clock.now()))
        assertThrows(.invalidDuration, try state.tapAndStart(minutes: .nan, now: clock.now()))
        for minutes in SproutRules.presetMinutes {
            var copy = state
            XCTAssertNoThrow(try copy.tapAndStart(minutes: Double(minutes), now: clock.now()))
        }
    }

    func testEmptySelectionCannotStart() throws {
        var state = SproutState()
        try state.pair(tagID: "tag", name: "", now: clock.now())
        assertThrows(.nothingSelected, try state.tapAndStart(minutes: 30, now: clock.now()))
    }

    func testCompletesOnceAndDatesToTheEnd() throws {
        var state = try SproutState.ready(now: clock.now())
        let start = clock.now().wall
        try state.tapAndStart(minutes: 30, now: clock.now())
        clock.advance(30 * minute - 1)
        XCTAssertNil(state.reconcile(now: clock.now()))
        clock.advance(600 * minute)
        XCTAssertNotNil(state.reconcile(now: clock.now()))
        XCTAssertNil(state.reconcile(now: clock.now()))
        XCTAssertEqual(state.history.count, 1)
        XCTAssertEqual(state.history[0].endedAt.timeIntervalSince(start), 30 * minute, accuracy: 0.01)
        XCTAssertEqual(state.history[0].focusedDuration, 30 * minute)
    }

    func testMovingTheClockForwardDoesNotFinishSession() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        clock.advance(10 * minute)
        clock.moment.wall += 5 * 3600
        XCTAssertNil(state.reconcile(now: clock.now()))
        XCTAssertEqual(state.activeSession!.remaining(at: clock.now()), 50 * minute, accuracy: 0.01)
        XCTAssertEqual(state.activeSession!.expectedEnd(at: clock.now()), clock.now().wall + 50 * minute)
    }

    func testMovingTheClockBackDoesNotExtendSession() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        clock.moment.wall -= 5 * 3600
        clock.advance(60 * minute)
        XCTAssertNotNil(state.reconcile(now: clock.now()))
    }

    func testRebootKeepsProgress() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        clock.advance(20 * minute)
        clock.reboot(after: 5 * minute)
        XCTAssertNil(state.reconcile(now: clock.now()))
        XCTAssertEqual(state.activeSession!.remaining(at: clock.now()), 35 * minute, accuracy: 0.01)
        // Clock changes after the reboot are caught again.
        clock.moment.wall += 3600
        XCTAssertEqual(state.activeSession!.remaining(at: clock.now()), 35 * minute, accuracy: 0.01)
        clock.advance(35 * minute)
        XCTAssertNotNil(state.reconcile(now: clock.now()))
    }

    func testUnknownBootFallsBackToWallClock() throws {
        clock.moment.bootID = nil
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 30, now: clock.now())
        clock.advance(15 * minute)
        XCTAssertNil(state.reconcile(now: clock.now()))
        clock.advance(15 * minute)
        XCTAssertNotNil(state.reconcile(now: clock.now()))
    }

    func testSettingsAreLockedDuringSession() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 30, now: clock.now())
        assertThrows(.lockedDuringSession, try state.setPreferences(Preferences()))
        assertThrows(.lockedDuringSession, try state.pair(tagID: "new", name: "", now: clock.now()))
        assertThrows(.lockedDuringSession, try state.unpair(tagID: "tag"))
    }

    func testAccountabilityLevelIsNotSelectableYet() throws {
        var state = SproutState()
        var preferences = Preferences()
        preferences.commitment = .accountability
        assertThrows(.commitmentUnavailable, try state.setPreferences(preferences))
    }

    // MARK: Early exit

    func testCommittedExitNeedsEveryStep() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        assertThrows(.noExitRequested, try state.confirmExit(now: clock.now()))
        try state.requestExit(now: clock.now())
        assertThrows(.exitNotReady, try state.submitReason("A good enough reason", now: clock.now()))
        assertThrows(.exitNotReady, try state.confirmExit(now: clock.now()))
        XCTAssertEqual(state.requestStart(now: clock.now()), .sessionActive)
        XCTAssertEqual(state.handleScan(tagID: "other", now: clock.now()), .unknownTag)
        XCTAssertEqual(state.activeSession?.exitStage(at: clock.now()), .awaitingScan)
        XCTAssertEqual(state.handleScan(tagID: "tag", now: clock.now()), .exitScanAccepted)
        assertThrows(.reasonTooShort, try state.submitReason("  short   ", now: clock.now()))
        try state.submitReason("A good enough reason", now: clock.now())
        clock.advance(5 * minute - 1)
        clock.moment.wall += 3600
        assertThrows(.exitNotReady, try state.confirmExit(now: clock.now()))
        clock.advance(1)
        let record = try state.confirmExit(now: clock.now())
        XCTAssertEqual(record.outcome, .endedEarly)
        XCTAssertEqual(record.reason, "A good enough reason")
        XCTAssertEqual(record.focusedDuration, 5 * minute, accuracy: 0.01)
        XCTAssertNil(state.activeSession)
    }

    func testStandardExitNeedsScanOnly() throws {
        var state = try SproutState.ready(commitment: .standard, now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        try state.requestExit(now: clock.now())
        assertThrows(.exitNotReady, try state.confirmExit(now: clock.now()))
        _ = state.handleScan(tagID: "tag", now: clock.now())
        XCTAssertEqual(try state.confirmExit(now: clock.now()).outcome, .endedEarly)
    }

    func testArmedExitExpires() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 120, now: clock.now())
        try state.requestExit(now: clock.now())
        _ = state.handleScan(tagID: "tag", now: clock.now())
        try state.submitReason("A good enough reason", now: clock.now())
        clock.advance(15 * minute)
        assertThrows(.noExitRequested, try state.confirmExit(now: clock.now()))
        XCTAssertNotNil(state.activeSession)
    }

    func testFinishingWhileCoolingOffCountsAsCompleted() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 15, now: clock.now())
        clock.advance(12 * minute)
        try state.requestExit(now: clock.now())
        _ = state.handleScan(tagID: "tag", now: clock.now())
        try state.submitReason("A good enough reason", now: clock.now())
        clock.advance(3 * minute)
        XCTAssertEqual(try state.confirmExit(now: clock.now()).outcome, .completed)
    }

    func testEmergencyNeedsNothing() throws {
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        XCTAssertEqual(state.emergencyRelease(now: clock.now())?.outcome, .emergency)
        XCTAssertNil(state.activeSession)
    }
}
