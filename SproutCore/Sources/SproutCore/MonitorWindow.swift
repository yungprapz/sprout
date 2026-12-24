import Foundation

/// The hour, minute and second interval handed to Device Activity.
///
/// Two constraints shape it. The system rejects intervals under 15 minutes, so
/// a schedule set late in a session starts in the past. Developers also report
/// that schedules with full dates miss their end callback, so only the time of
/// day is used.
public struct MonitorWindow: Equatable, Sendable {
    public let start: DateComponents
    public let end: DateComponents

    static let minimumLength: TimeInterval = 16 * 60

    public init(now: Date, sessionEnd: Date, calendar: Calendar = .current) {
        let roundedEnd = Date(timeIntervalSince1970: sessionEnd.timeIntervalSince1970.rounded(.up))
        let start = min(now, roundedEnd.addingTimeInterval(-Self.minimumLength))
        self.start = calendar.dateComponents([.hour, .minute, .second], from: start)
        self.end = calendar.dateComponents([.hour, .minute, .second], from: roundedEnd)
    }

    /// Whether an existing schedule's end already matches this one, give or
    /// take rounding. Used to avoid restarting a schedule that is correct,
    /// since stopping one triggers another callback.
    public func endMatches(_ other: DateComponents) -> Bool {
        func seconds(_ c: DateComponents) -> Int { (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60 + (c.second ?? 0) }
        let gap = abs(seconds(end) - seconds(other))
        return min(gap, 86_400 - gap) <= 5
    }
}
