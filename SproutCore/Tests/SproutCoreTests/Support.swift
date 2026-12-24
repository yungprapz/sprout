import Foundation
import XCTest
@testable import SproutCore

final class FakeClock: SproutClock, @unchecked Sendable {
    var moment = Moment(wall: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 1000, bootID: "a")
    func now() -> Moment { moment }
    func advance(_ seconds: TimeInterval) {
        moment.wall += seconds
        moment.monotonic += seconds
    }
    func reboot(after seconds: TimeInterval) {
        moment = Moment(wall: moment.wall + seconds, monotonic: 5, bootID: UUID().uuidString)
    }
}

final class FakeRestrictor: Restrictor {
    var applied: RestrictionPlan?
    var fails = false
    func apply(_ plan: RestrictionPlan) throws {
        // Like the real one, a failure can leave some settings behind.
        applied = plan
        if fails { throw CocoaError(.featureUnsupported) }
    }
    func clear() { applied = nil }
}

final class FakeScheduler: EndScheduler {
    var end: Date?
    var fails = false
    func ensureScheduled(end: Date, now: Date) throws {
        if fails { throw CocoaError(.featureUnsupported) }
        self.end = end
    }
    func cancel() { end = nil }
}

let minute: TimeInterval = 60

extension SproutState {
    static func ready(commitment: CommitmentLevel = .committed, now: Moment) throws -> SproutState {
        var state = SproutState()
        try state.pair(tagID: "tag", name: "Kitchen", now: now)
        var preferences = Preferences()
        preferences.commitment = commitment
        preferences.essentials = AppSelection(data: Data([1]), itemCount: 3)
        try state.setPreferences(preferences)
        return state
    }

    mutating func tapAndStart(minutes: Double, now: Moment) throws {
        guard case .readyToStart(let permit) = handleScan(tagID: "tag", now: now) else {
            return XCTFail("expected a start permit")
        }
        _ = try start(permit, duration: minutes * minute, now: now)
    }
}

func assertThrows<T>(_ expected: SproutError, _ body: @autoclosure () throws -> T,
                     file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertThrowsError(try body(), file: file, line: line) {
        XCTAssertEqual($0 as? SproutError, expected, file: file, line: line)
    }
}
