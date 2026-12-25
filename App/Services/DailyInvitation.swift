import SproutCore
import UserNotifications

/// The daily notification that invites the person to start a session. Tapping
/// it opens the screen for choosing a length.
@MainActor
enum DailyInvitation {
    nonisolated static let prefix = "sprout.daily."
    private static let lines = [
        "Your garden is ready when you are.",
        "A little time away from your phone grows a new plant.",
        "Pick a length, plant it and put your phone down.",
    ]
    private static var planned: [DateComponents]?

    static func sync(_ state: SproutState, now: Moment) {
        let days = DailyReminder.schedule(for: state, now: now.wall)
        guard days != planned else { return }
        planned = days
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<DailyReminder.daysAhead).map { prefix + "\($0)" })
        for (index, day) in days.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = "Time to grow something?"
            content.body = lines[(day.day ?? 0) % lines.count]
            content.sound = .default
            center.add(UNNotificationRequest(identifier: prefix + "\(index)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: day, repeats: false)))
        }
    }
}

final class NotificationTaps: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationTaps()

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.notification.request.identifier.hasPrefix(DailyInvitation.prefix) {
            Task { @MainActor in ShortcutInbox.shared.tapCount += 1 }
        }
        completionHandler()
    }
}
