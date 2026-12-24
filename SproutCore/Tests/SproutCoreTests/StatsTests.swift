import XCTest
@testable import SproutCore

final class StatsTests: XCTestCase {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    func date(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    func record(_ end: Date, minutes: Double = 30, _ outcome: SessionOutcome = .completed) -> SessionRecord {
        SessionRecord(startedAt: end - minutes * minute, endedAt: end, plannedDuration: minutes * minute,
                      focusedDuration: minutes * minute, outcome: outcome)
    }

    func stats(_ history: [SessionRecord], now: Date) -> FocusStats {
        FocusStats(history: history, now: now, calendar: calendar)
    }

    func testEmpty() {
        let result = stats([], now: date(6, 1))
        XCTAssertEqual(result.currentStreak, 0)
        XCTAssertEqual(result.longestStreak, 0)
        XCTAssertNil(result.completionRate)
    }

    func testStreakSurvivesUntilTodayEnds() {
        let history = [record(date(6, 1)), record(date(6, 2)), record(date(6, 3))]
        XCTAssertEqual(stats(history, now: date(6, 3)).currentStreak, 3)
        XCTAssertEqual(stats(history, now: date(6, 4, 23)).currentStreak, 3)
        XCTAssertEqual(stats(history, now: date(6, 5, 1)).currentStreak, 0)
        XCTAssertEqual(stats(history, now: date(6, 5)).longestStreak, 3)
    }

    func testShortOrUnfinishedSessionsDoNotQualify() {
        let history = [record(date(6, 1), minutes: 15), record(date(6, 1), .endedEarly), record(date(6, 1), .emergency)]
        let result = stats(history, now: date(6, 1))
        XCTAssertEqual(result.currentStreak, 0)
        XCTAssertEqual(result.completionRate, 0.5)
        XCTAssertEqual(result.focusedToday, 15 * minute)
        XCTAssertEqual(result.emergencyExits, 1)
    }

    func testStreakAcrossDaylightSaving() {
        // Toronto changes clocks on 8 March and 1 November 2026.
        for (month, days) in [(3, 6...10), (10, 30...31)] {
            let history = days.map { record(date(month, $0, 23)) }
            XCTAssertEqual(stats(history, now: date(month, days.upperBound, 23)).currentStreak, days.count)
        }
        let autumn = [record(date(10, 31)), record(date(11, 1)), record(date(11, 2))]
        XCTAssertEqual(stats(autumn, now: date(11, 2)).currentStreak, 3)
    }

    func testDaysWithoutEarlyExit() {
        XCTAssertEqual(stats([record(date(6, 1))], now: date(6, 3)).daysWithoutEarlyExit, 3)
        let history = [record(date(6, 1)), record(date(6, 2), .endedEarly)]
        XCTAssertEqual(stats(history, now: date(6, 2)).daysWithoutEarlyExit, 0)
        XCTAssertEqual(stats(history, now: date(6, 5)).daysWithoutEarlyExit, 3)
    }

    func testMonitorWindow() {
        // 15 minutes is padded past the system minimum, across midnight.
        let now = date(6, 1, 0)
        let window = MonitorWindow(now: now, sessionEnd: now + 15 * minute, calendar: calendar)
        XCTAssertEqual([window.start.hour, window.start.minute], [23, 59])
        XCTAssertEqual([window.end.hour, window.end.minute], [0, 15])
        XCTAssertNil(window.end.day)
        XCTAssertTrue(window.endMatches(DateComponents(hour: 0, minute: 14, second: 58)))
        XCTAssertFalse(window.endMatches(DateComponents(hour: 0, minute: 16, second: 0)))
        let midnight = MonitorWindow(now: now, sessionEnd: now + 86_400, calendar: calendar)
        XCTAssertTrue(midnight.endMatches(DateComponents(hour: 23, minute: 59, second: 58)))
        let long = MonitorWindow(now: now, sessionEnd: now + 3600, calendar: calendar)
        XCTAssertEqual(long.start.hour, 0)
    }
}
