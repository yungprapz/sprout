import Foundation

/// Fixed goals from the product brief. Each stays earned once reached.
public enum Milestone: String, CaseIterable, Sendable {
    case firstStep, onARoll, oneWeekStrong, buildingHabits, unstoppable, growingStrong, centuryClub, rooted

    public var title: String {
        switch self {
        case .firstStep: return "First Step"
        case .onARoll: return "On a Roll"
        case .oneWeekStrong: return "One Week Strong"
        case .buildingHabits: return "Building Habits"
        case .unstoppable: return "Unstoppable"
        case .growingStrong: return "Growing Strong"
        case .centuryClub: return "Century Club"
        case .rooted: return "Rooted"
        }
    }

    public enum Unit: Sendable { case sessions, streakDays, hours }

    public var goal: (count: Int, unit: Unit) {
        switch self {
        case .firstStep: return (1, .sessions)
        case .onARoll: return (3, .streakDays)
        case .oneWeekStrong: return (7, .streakDays)
        case .buildingHabits: return (14, .streakDays)
        case .unstoppable: return (30, .streakDays)
        case .growingStrong: return (50, .hours)
        case .centuryClub: return (100, .sessions)
        case .rooted: return (100, .streakDays)
        }
    }

    public func isEarned(_ stats: FocusStats) -> Bool { count(stats, streak: stats.longestStreak) >= goal.count }

    /// Progress towards the goal. An unearned streak counts from the current one.
    public func current(_ stats: FocusStats) -> Int {
        isEarned(stats) ? goal.count : count(stats, streak: stats.currentStreak)
    }

    public func fraction(_ stats: FocusStats) -> Double { Double(current(stats)) / Double(goal.count) }

    private func count(_ stats: FocusStats, streak: Int) -> Int {
        switch goal.unit {
        case .sessions: return stats.completedSessions
        case .streakDays: return streak
        case .hours: return Int(stats.totalFocused / 3600)
        }
    }

    /// The closest goal still to reach, because a near goal motivates most.
    public static func next(_ stats: FocusStats) -> Milestone? {
        allCases.filter { !$0.isEarned(stats) }.max { $0.fraction(stats) < $1.fraction(stats) }
    }

    /// Goals reached by the most recent session.
    public static func newlyEarned(history: [SessionRecord], calendar: Calendar = .current) -> [Milestone] {
        guard let last = history.last else { return [] }
        let after = FocusStats(history: history, now: last.endedAt, calendar: calendar)
        let before = FocusStats(history: history.dropLast(), now: last.endedAt, calendar: calendar)
        return allCases.filter { $0.isEarned(after) && !$0.isEarned(before) }
    }
}

public struct DayMark: Equatable, Identifiable, Sendable {
    public var id: Date
    public var qualifies: Bool
    public var isToday: Bool

    /// The seven days ending today, oldest first.
    public static func week(history: [SessionRecord], now: Date, calendar: Calendar = .current) -> [DayMark] {
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().map { back in
            let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -back, to: today)!)
            let done = history.contains {
                $0.outcome == .completed && $0.plannedDuration >= SproutRules.streakMinimum
                    && calendar.isDate($0.endedAt, inSameDayAs: day)
            }
            return DayMark(id: day, qualifies: done, isToday: back == 0)
        }
    }
}

extension SproutState {
    /// One plant for each completed session, oldest first. Leaving early never
    /// removes one.
    public var garden: [Plant] { completedSessions.map(\.plant) }

    public var completedSessions: [SessionRecord] { history.filter { $0.outcome == .completed } }
}

extension SessionRecord {
    public var plant: Plant { Plant(duration: plannedDuration) }
}
