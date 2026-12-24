import DeviceActivity
import os
import SproutCore

/// Woken by the system when a session's time is up, even if the app is closed.
final class SproutMonitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        do {
            // The session's own clock decides. If time remains, for example
            // after a time zone change, this reschedules instead of unblocking.
            _ = try NativeEnforcement.makeCoordinator().converge(tolerance: 5)
        } catch {
            Logger(subsystem: "sprout", category: "monitor").error("Could not finish session: \(error)")
        }
    }
}
