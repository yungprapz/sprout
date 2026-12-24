import XCTest
@testable import SproutCore

final class CoordinatorTests: XCTestCase {
    let clock = FakeClock()
    let restrictor = FakeRestrictor()
    let scheduler = FakeScheduler()
    var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try store().transaction { $0.state = try .ready(now: self.clock.now()) }
    }

    override func tearDown() { try? FileManager.default.removeItem(at: directory) }

    func store() throws -> StateStore { try StateStore(directory: directory) }

    /// A fresh coordinator, as after a relaunch or in the extension.
    func coordinator() throws -> SessionCoordinator {
        SessionCoordinator(store: try store(), restrictor: restrictor, scheduler: scheduler, clock: clock)
    }

    func start(minutes: Double) throws {
        let coordinator = try coordinator()
        guard case .readyToStart(let permit) = try coordinator.update({ $0.handleScan(tagID: "tag", now: $1) })
        else { return XCTFail("no permit") }
        _ = try coordinator.start(permit, duration: minutes * minute)
    }

    func testStartBlocksAndSchedules() throws {
        try start(minutes: 30)
        XCTAssertNotNil(restrictor.applied)
        XCTAssertEqual(scheduler.end, clock.now().wall + 30 * minute)
    }

    func testExtensionLiftsRestrictionsAtTheEnd() throws {
        try start(minutes: 30)
        clock.advance(30 * minute - 2)
        XCTAssertNil(try coordinator().converge(tolerance: 5).state.activeSession)
        XCTAssertNil(restrictor.applied)
        XCTAssertNil(scheduler.end)
        XCTAssertEqual(try coordinator().converge().state.history.count, 1)
    }

    func testEarlyCallbackKeepsBlockingAndReschedules() throws {
        try start(minutes: 60)
        clock.advance(10 * minute)
        clock.moment.wall += 50 * minute
        XCTAssertNotNil(try coordinator().converge(tolerance: 5).state.activeSession)
        XCTAssertNotNil(restrictor.applied)
        XCTAssertEqual(scheduler.end, clock.now().wall + 50 * minute)
    }

    func testRelaunchRestoresMissingRestrictions() throws {
        try start(minutes: 30)
        restrictor.applied = nil
        _ = try coordinator().converge()
        XCTAssertNotNil(restrictor.applied)
    }

    func testFailedStartLeavesNothingBehind() throws {
        for breakIt in [{ self.scheduler.fails = true }, { self.scheduler.fails = false; self.restrictor.fails = true }] {
            breakIt()
            XCTAssertThrowsError(try start(minutes: 30))
            XCTAssertNil(restrictor.applied)
            XCTAssertNil(scheduler.end)
            let state = try store().transaction { $0.state }
            XCTAssertNil(state.activeSession)
            XCTAssertTrue(state.history.isEmpty)
        }
    }

    func testRestrictionTestEndsAtNextConverge() throws {
        try coordinator().beginRestrictionTest()
        XCTAssertNotNil(restrictor.applied)
        _ = try coordinator().converge()
        XCTAssertNil(restrictor.applied)
    }

    func testAlwaysBlockedAppsApplyOnlyToEssentialsOnly() throws {
        let named = AppSelection(data: Data([2]), itemCount: 2)
        try coordinator().update { state, _ in
            var preferences = state.preferences
            preferences.alwaysBlocked = named
            preferences.custom = AppSelection(data: Data([3]), itemCount: 1)
            try state.setPreferences(preferences)
        }
        try coordinator().beginRestrictionTest()
        XCTAssertEqual(restrictor.applied?.alwaysBlocked, named)
        try coordinator().update { state, _ in
            var preferences = state.preferences
            preferences.mode = .custom
            try state.setPreferences(preferences)
        }
        try start(minutes: 30)
        XCTAssertNil(restrictor.applied?.alwaysBlocked)
    }

    func testPlanSavedBeforeAlwaysBlockStillLoads() throws {
        let old = Data(#"{"mode":"essentialsOnly","selection":{"data":"AQ==","itemCount":3},"blockAppInstallation":false}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(RestrictionPlan.self, from: old).alwaysBlocked)
    }

    func testFailedRestrictionTestLeavesNothingBlocked() throws {
        restrictor.fails = true
        XCTAssertThrowsError(try coordinator().beginRestrictionTest())
        XCTAssertNil(restrictor.applied)
    }

    func testEnforcementFailureIsReported() throws {
        try start(minutes: 30)
        restrictor.fails = true
        let snapshot = try coordinator().converge()
        XCTAssertNotNil(snapshot.enforcementError)
        XCTAssertNotNil(snapshot.state.activeSession)
    }

    func testCorruptStateReleasesRestrictions() throws {
        try start(minutes: 30)
        try Data("nonsense".utf8).write(to: directory.appendingPathComponent("state.json"))
        let snapshot = try coordinator().converge()
        XCTAssertTrue(snapshot.recoveredFromCorruption)
        XCTAssertNil(restrictor.applied)
        XCTAssertFalse(try coordinator().converge().recoveredFromCorruption)
    }

    func testEmergencyReleaseLiftsEvenIfStateIsUnreadable() throws {
        try start(minutes: 30)
        let file = directory.appendingPathComponent("state.json")
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        XCTAssertThrowsError(try coordinator().emergencyRelease())
        XCTAssertNil(restrictor.applied)
    }

    func testStateSurvivesRoundTrip() throws {
        try start(minutes: 30)
        let first = try store().transaction { $0.state }
        XCTAssertEqual(try store().transaction { $0.state }, first)
        XCTAssertNotNil(first.activeSession)
    }

    func testConcurrentTransactionsDoNotLoseUpdates() throws {
        let stores = try (0..<4).map { _ in try store() }
        DispatchQueue.concurrentPerform(iterations: 40) { index in
            try? stores[index % 4].transaction {
                try $0.state.pair(tagID: "t\(index)", name: "", now: self.clock.now())
            }
        }
        XCTAssertEqual(try store().transaction { $0.state.tags.count }, 41)
    }
}
