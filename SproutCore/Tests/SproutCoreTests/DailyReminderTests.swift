import XCTest
@testable import SproutCore

final class DailyReminderTests: XCTestCase {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func days(_ state: SproutState, _ now: Date) -> [DateComponents] {
        DailyReminder.schedule(for: state, now: now, calendar: calendar)
    }

    func remind(_ state: inout SproutState, at minute: Int) throws {
        var preferences = state.preferences
        preferences.reminderMinute = minute
        try state.setPreferences(preferences)
    }

    func testOffUntilATimeIsChosen() throws {
        XCTAssertTrue(days(SproutState(), date(25, 9)).isEmpty)
        // Preferences saved before reminders existed still load.
        XCTAssertNil(try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(Preferences())).reminderMinute)
    }

    func testRemindsEveryDayAtTheChosenTime() throws {
        var state = SproutState()
        try remind(&state, at: 19 * 60 + 30)
        let result = days(state, date(25, 9))
        XCTAssertEqual(result.count, 30)
        XCTAssertEqual(result.first, DateComponents(year: 2026, month: 12, day: 25, hour: 19, minute: 30))
        XCTAssertEqual(result[7], DateComponents(year: 2027, month: 1, day: 1, hour: 19, minute: 30))
        XCTAssertEqual(days(state, date(25, 20)).first?.day, 26)
    }

    func testSkipsTodayOnlyAfterAFinishedSession() {
        func record(_ day: Int, _ outcome: SessionOutcome) -> SessionRecord {
            SessionRecord(startedAt: date(day, 7), endedAt: date(day, 8), plannedDuration: 3600,
                          focusedDuration: 3600, outcome: outcome)
        }
        func firstDay(_ history: [SessionRecord]) -> Int? {
            DailyReminder.schedule(minute: 19 * 60, isBusy: false, history: history, now: date(25, 9),
                                   calendar: calendar).first?.day
        }
        XCTAssertEqual(firstDay([record(24, .completed), record(25, .endedEarly)]), 25)
        XCTAssertEqual(firstDay([record(25, .completed)]), 26)
    }

    func testSkipsTodayDuringASession() throws {
        let clock = FakeClock()
        var state = try SproutState.ready(commitment: .standard, now: clock.now())
        try remind(&state, at: 24 * 60 - 1)
        let now = clock.now().wall
        let before = days(state, now).first
        guard case .readyToStart(let permit) = state.requestStart(now: clock.now()) else { return XCTFail("no permit") }
        _ = try state.start(permit, duration: 30 * minute, now: clock.now())
        XCTAssertNotEqual(days(state, now).first, before)
    }
}
