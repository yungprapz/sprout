import ActivityKit
import Foundation
import SproutCore

/// Keeps the Lock Screen countdown in line with the session. It is only a
/// display: blocking and unblocking never depend on it.
@MainActor
enum SessionCountdown {
    private static let shownKey = "countdownShownFor"

    static func sync(_ session: FocusSession?, now: Moment) {
        let running = Activity<SessionActivityAttributes>.activities
        for activity in running where activity.attributes.sessionID != session?.id {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        guard let session else { return }

        // The system's clock, because simulated time can run ahead of it.
        let end = Date().addingTimeInterval(session.remaining(at: now))
        let state = SessionActivityAttributes.ContentState(start: end.addingTimeInterval(-session.duration), end: end,
                                                           growth: session.growth(at: now))
        // Going stale at the end is what turns the countdown into a flower
        // without Sprout having to run.
        let content = ActivityContent(state: state, staleDate: end)
        if let current = running.first(where: { $0.attributes.sessionID == session.id }) {
            Task { await current.update(content) }
            return
        }
        // Shown once per session, so swiping it away is respected.
        guard UserDefaults.standard.string(forKey: shownKey) != session.id.uuidString,
              ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let time = Format.words(session.duration)
        let attributes = SessionActivityAttributes(
            sessionID: session.id, plant: session.plant, title: session.title,
            summary: session.intention.map { "\(time) for \($0.lowercased())" } ?? time)
        if (try? Activity.request(attributes: attributes, content: content)) != nil {
            UserDefaults.standard.set(session.id.uuidString, forKey: shownKey)
        }
    }
}
