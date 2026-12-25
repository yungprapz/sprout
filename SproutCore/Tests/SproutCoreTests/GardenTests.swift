import XCTest
@testable import SproutCore

final class GardenTests: XCTestCase {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()
    let noon = Date(timeIntervalSince1970: 1_780_329_600)

    func sessions(_ count: Int, minutes: Double = 30) -> [SessionRecord] {
        (0..<count).map { index in
            let end = calendar.date(byAdding: .day, value: index - count + 1, to: noon)!
            return SessionRecord(startedAt: end - minutes * minute, endedAt: end, plannedDuration: minutes * minute,
                                 focusedDuration: minutes * minute, outcome: .completed)
        }
    }

    func stats(_ history: [SessionRecord], daysLater: Double = 0) -> FocusStats {
        FocusStats(history: history, now: noon + daysLater * 86_400, calendar: calendar)
    }

    func testEveryPresetGrowsADifferentPlant() {
        let plants = SproutRules.presetMinutes.map { Plant(duration: Double($0) * minute) }
        XCTAssertEqual(plants, Plant.allCases)
        XCTAssertEqual(Plant(duration: SproutRules.maximumDuration), .blossom)
    }

    func testDrawingsStayFiniteThroughGrowth() {
        for plant in Plant.allCases {
            for step in -1...21 {
                for shape in plant.drawing(growth: Double(step) / 20).shapes {
                    for case .move(let point) in shape.segments {
                        XCTAssertTrue(point.x.isFinite && point.y.isFinite)
                        XCTAssertLessThan(abs(point.x) + abs(point.y), 3)
                    }
                }
            }
        }
    }

    func testPlantsKeepTheirPlaceAsTheGardenGrows() {
        func spots(_ count: Int) -> [Int: Drawing.Point] {
            let places = GardenScene.placements(plants: Array(repeating: .daisy, count: count), width: 390, height: 600)
            return Dictionary(uniqueKeysWithValues: places.map { ($0.index, $0.origin) })
        }
        XCTAssertEqual(spots(0), [:])
        let before = spots(12), after = spots(15)
        XCTAssertEqual(after.count, GardenScene.capacity)
        XCTAssertEqual(after.keys.min(), 3)
        for index in 3..<12 { XCTAssertEqual(before[index], after[index]) }
    }

    func testSeasonsAndDayPhases() {
        XCTAssertEqual((1...12).map { Season(month: $0) }.filter { $0 == .winter }.count, 3)
        XCTAssertEqual(Season(month: 12), .winter)
        XCTAssertEqual(Season(month: 12, isSouthern: true), .summer)
        XCTAssertEqual(Season(month: 6, isSouthern: true), .winter)
        XCTAssertEqual([2, 6, 12, 19, 23].map { DayPhase(hour: $0) }, [.night, .dawn, .day, .dusk, .night])
    }

    func testVisitorsArriveAsTheGardenFills() {
        func shapes(_ count: Int, _ season: Season, _ phase: DayPhase = .day) -> Int {
            GardenScene.ambience(plantCount: count, season: season, phase: phase, time: 3, width: 390, height: 600).shapes.count
        }
        XCTAssertEqual(shapes(2, .summer), 0)
        XCTAssertLessThan(shapes(3, .summer), shapes(6, .summer))
        XCTAssertLessThan(shapes(6, .summer), shapes(10, .summer))
        XCTAssertEqual(shapes(10, .summer, .night), 0)
        XCTAssertLessThan(shapes(2, .winter), shapes(3, .winter))
    }

    func testMilestonesStayEarnedAfterAStreakEnds() {
        let history = sessions(3)
        XCTAssertTrue(Milestone.onARoll.isEarned(stats(history)))
        XCTAssertTrue(Milestone.onARoll.isEarned(stats(history, daysLater: 9)))
        XCTAssertEqual(Milestone.oneWeekStrong.current(stats(history)), 3)
        XCTAssertEqual(Milestone.oneWeekStrong.current(stats(history, daysLater: 9)), 0)
    }

    func testNextAndNewlyEarned() {
        XCTAssertEqual(Milestone.next(stats(sessions(2))), .onARoll)
        XCTAssertEqual(Milestone.newlyEarned(history: sessions(1), calendar: calendar), [.firstStep])
        XCTAssertEqual(Milestone.newlyEarned(history: sessions(3), calendar: calendar), [.onARoll])
        XCTAssertEqual(Milestone.newlyEarned(history: sessions(4), calendar: calendar), [])
    }

    func testWeek() {
        let week = DayMark.week(history: sessions(2), now: noon, calendar: calendar)
        XCTAssertEqual(week.map(\.qualifies), [false, false, false, false, false, true, true])
        XCTAssertEqual(week.filter(\.isToday).count, 1)
        XCTAssertTrue(DayMark.week(history: sessions(2, minutes: 15), now: noon, calendar: calendar).allSatisfy { !$0.qualifies })
    }

    func testEarlyExitKeepsGarden() throws {
        let clock = FakeClock()
        var state = try SproutState.ready(commitment: .standard, now: clock.now())
        try state.tapAndStart(minutes: 30, now: clock.now())
        clock.advance(30 * minute)
        state.reconcile(now: clock.now())
        try state.tapAndStart(minutes: 60, now: clock.now())
        _ = state.emergencyRelease(now: clock.now())
        XCTAssertEqual(state.garden, [.daisy])
    }

    /// State saved before intentions existed must still open.
    func testOldSessionsDecode() throws {
        let clock = FakeClock()
        var state = try SproutState.ready(now: clock.now())
        try state.tapAndStart(minutes: 30, now: clock.now())
        XCTAssertNil(state.activeSession?.intention)
        let data = try JSONEncoder().encode(state)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("intention"))
        XCTAssertEqual(try JSONDecoder().decode(SproutState.self, from: data), state)
    }
}
