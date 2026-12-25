import Foundation

/// When to invite the person to start a session.
public enum DailyReminder {
    /// iOS keeps at most 64 pending notifications for each app. Opening Sprout
    /// plans the days again, so the reminders run out only after a month away.
    public static let daysAhead = 30
    public static let defaultMinute = 19 * 60

    /// The coming reminders, in local time. Today is left out once its time has
    /// passed, during a session, or after a finished one.
    public static func schedule(for state: SproutState, now: Date, calendar: Calendar = .current) -> [DateComponents] {
        schedule(minute: state.preferences.reminderMinute, isBusy: state.activeSession != nil, history: state.history,
                 now: now, calendar: calendar)
    }

    static func schedule(minute: Int?, isBusy: Bool, history: [SessionRecord], now: Date,
                         calendar: Calendar) -> [DateComponents] {
        guard let minute else { return [] }
        let clock = calendar.dateComponents([.hour, .minute], from: now)
        let isPast = (clock.hour ?? 0) * 60 + (clock.minute ?? 0) >= minute
        let isDone = isBusy || history.contains {
            $0.outcome == .completed && calendar.isDate($0.endedAt, inSameDayAs: now)
        }
        let first = isPast || isDone ? 1 : 0
        return (first..<first + daysAhead).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { return nil }
            var parts = calendar.dateComponents([.year, .month, .day], from: day)
            parts.hour = minute / 60
            parts.minute = minute % 60
            return parts
        }
    }
}
