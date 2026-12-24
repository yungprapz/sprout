import Foundation

public struct FocusStats: Equatable, Sendable {
    public var currentStreak = 0
    public var longestStreak = 0
    public var daysWithoutEarlyExit = 0
    public var completedSessions = 0
    public var earlyExits = 0
    public var emergencyExits = 0
    public var focusedToday: TimeInterval = 0
    public var totalFocused: TimeInterval = 0
    /// `nil` until there is a session to measure. Emergencies are left out.
    public var completionRate: Double?

    public init(history: [SessionRecord], now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let completed = history.filter { $0.outcome == .completed }
        completedSessions = completed.count
        earlyExits = history.filter { $0.outcome == .endedEarly }.count
        emergencyExits = history.filter { $0.outcome == .emergency }.count
        totalFocused = completed.reduce(0) { $0 + $1.focusedDuration }
        focusedToday = completed.filter { calendar.isDate($0.endedAt, inSameDayAs: now) }
            .reduce(0) { $0 + $1.focusedDuration }
        if completedSessions + earlyExits > 0 {
            completionRate = Double(completedSessions) / Double(completedSessions + earlyExits)
        }

        let days = Set(completed.filter { $0.plannedDuration >= SproutRules.streakMinimum }
            .map { calendar.startOfDay(for: $0.endedAt) })
        func dayBefore(_ day: Date) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: day)!)
        }
        func run(endingOn last: Date) -> Int {
            var day = last, count = 0
            while days.contains(day) {
                count += 1
                day = dayBefore(day)
            }
            return count
        }
        // Today still has time left, so yesterday's streak is not lost yet.
        currentStreak = run(endingOn: days.contains(today) ? today : dayBefore(today))
        longestStreak = days.map(run(endingOn:)).max() ?? 0

        func daysSince(_ date: Date) -> Int {
            max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0)
        }
        if let lastExit = history.last(where: { $0.outcome == .endedEarly }) {
            daysWithoutEarlyExit = daysSince(lastExit.endedAt)
        } else if let first = history.first {
            daysWithoutEarlyExit = daysSince(first.startedAt) + 1
        }
    }
}
