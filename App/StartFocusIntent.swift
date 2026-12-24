import AppIntents
import Observation

/// Run by a Shortcuts "NFC" automation so that tapping the sticker opens Sprout
/// without going through the Home Screen. It can only offer to start a session.
struct StartFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a focus session"
    static let description = IntentDescription("Opens Sprout so you can choose how long to focus.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        ShortcutInbox.shared.tapCount += 1
        return .result()
    }
}

struct SproutShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartFocusIntent(), phrases: ["Start a focus session with \(.applicationName)"],
                    shortTitle: "Start focus", systemImageName: "leaf")
    }
}

@MainActor
@Observable
final class ShortcutInbox {
    static let shared = ShortcutInbox()
    var tapCount = 0
    private init() {}
}
