import Foundation
import Observation
import SproutCore

enum BlockingTest: Equatable {
    case idle
    case running(report: String)
    case finished(report: String)
}

@MainActor
@Observable
final class AppModel {
    private(set) var state = SproutState()
    private(set) var now: Moment
    private(set) var isScanning = false
    /// Restrictions should be on but are not.
    private(set) var enforcementProblem: String?
    private(set) var completedRecord: SessionRecord?
    private(set) var blockingTest = BlockingTest.idle
    /// The plant that has just been added, until it settles into the garden.
    var newPlantID: UUID?
    var startPermit: StartPermit?
    var message: String?

    let services: Services
    private let acknowledgedKey: String

    init(services: Services) {
        self.services = services
        now = services.clock.now()
        acknowledgedKey = services.mode == .native ? "acknowledged" : "acknowledgedSimulated"
    }

    var stats: FocusStats { FocusStats(history: state.history, now: now.wall) }

    // MARK: Keeping up to date

    /// Called when the app opens or returns from the background. A system
    /// prompt or Control Center does not count, so neither ends a test.
    func returnedToForeground() {
        let report = services.blockingReport()
        refresh()
        if case .running = blockingTest { blockingTest = .finished(report: report) }
    }

    /// Finishes elapsed sessions and repairs restrictions.
    func refresh() {
        do {
            let snapshot = try services.coordinator.converge()
            show(snapshot.state)
            if snapshot.recoveredFromCorruption {
                message = "Sprout could not read its saved data and had to start again. Nothing is blocked."
            }
            if state.activeSession != nil, services.authorizer.isDenied {
                enforcementProblem = "Screen Time access is off, so Sprout cannot block apps. You can turn it back on in Settings."
            } else {
                enforcementProblem = snapshot.enforcementError.map { "Blocking may be off. \($0.localizedDescription)" }
            }
        } catch {
            report(error)
        }
    }

    /// Called every second while a session is on screen.
    func tick() {
        now = services.clock.now()
        guard let session = state.activeSession else { return }
        if session.remaining(at: now) <= 0 || session.exitStage(at: now) == .expired { refresh() }
    }

    private func show(_ new: SproutState) {
        state = new
        now = services.clock.now()
        if new.activeSession != nil { startPermit = nil }
        SessionCountdown.sync(new.activeSession, now: now)
        DailyInvitation.sync(new, now: now)
        if let last = new.history.last, last.outcome == .completed,
           UserDefaults.standard.string(forKey: acknowledgedKey) != last.id.uuidString {
            completedRecord = last
        }
    }

    func acknowledgeCompletion() {
        UserDefaults.standard.set(completedRecord?.id.uuidString, forKey: acknowledgedKey)
        newPlantID = completedRecord?.id
        completedRecord = nil
    }

    // MARK: Setup

    func allowScreenTime() async -> Bool {
        do {
            try await services.authorizer.request()
            await CompletionReminder.requestPermission()
            return true
        } catch {
            message = "Sprout needs Screen Time access to block apps. \(error.localizedDescription)"
            return false
        }
    }

    func pairTag() async {
        guard let tagID = await scan(prompt: "Hold your sticker near the top of your iPhone.") else { return }
        perform { state, now in
            try state.pair(tagID: tagID, name: "Sprout sticker", now: now)
        }
    }

    func unpair(_ tag: RegisteredTag) {
        perform { state, _ in try state.unpair(tagID: tag.id) }
    }

    /// Checks a sticker without starting anything.
    func testTag() async -> Bool {
        guard let tagID = await scan(prompt: "Tap your sticker to test it.") else { return false }
        let matches = state.tags.contains { $0.id == tagID }
        if !matches { message = "That is a different sticker." }
        return matches
    }

    /// Blocks for real until the person leaves Sprout and comes back.
    func testBlocking() async {
        do {
            try await services.authorizer.request()
            try services.coordinator.beginRestrictionTest()
            blockingTest = .running(report: services.blockingReport())
        } catch {
            blockingTest = .idle
            report(error)
        }
    }

    func updatePreferences(_ change: (inout Preferences) -> Void) {
        var preferences = state.preferences
        change(&preferences)
        perform { state, _ in try state.setPreferences(preferences) }
    }

    func setReminder(_ minute: Int?) async {
        if minute != nil, await !CompletionReminder.requestPermission() {
            message = "Notifications are off for Sprout. Turn them on in the Settings app, under Notifications, then try again."
            return
        }
        updatePreferences { $0.reminderMinute = minute }
    }

    func finishOnboarding() {
        perform { state, _ in state.hasCompletedOnboarding = true }
    }

    // MARK: Sessions

    func tapSticker() async {
        guard let tagID = await scan(prompt: "Tap your Sprout sticker.") else { return }
        perform { state, now in state.handleScan(tagID: tagID, now: now) }.map(handle)
    }

    /// From the button on Home or a Shortcuts automation.
    func requestStart() {
        guard state.hasCompletedOnboarding else { return }
        perform { state, now in state.requestStart(now: now) }.map(handle)
    }

    private func handle(_ outcome: ScanOutcome) {
        switch outcome {
        case .unknownTag: message = "This sticker is not paired with Sprout."
        case .readyToStart(let permit): startPermit = permit
        case .sessionActive: message = "Your session is still going. Tapping again does not end it."
        case .exitScanAccepted: break
        }
    }

    func start(minutes: Int, intention: String?) async {
        guard let permit = startPermit else { return }
        do {
            try await services.authorizer.request()
            let session = try services.coordinator.start(permit, duration: TimeInterval(minutes * 60),
                                                             intention: intention)
            if services.mode == .native {
                CompletionReminder.schedule(after: session.remaining(at: services.clock.now()))
            }
            startPermit = nil
        } catch {
            report(error)
        }
        refresh()
    }

    // MARK: Leaving early

    /// Standard needs only the sticker, so one tap ends the session.
    func unlockWithSticker() async {
        requestExit()
        guard let tagID = await scan(prompt: "Tap your sticker to unlock your apps."),
              let outcome = perform({ state, now in state.handleScan(tagID: tagID, now: now) }) else {
            return cancelExit()
        }
        switch outcome {
        case .exitScanAccepted: confirmExit()
        case .unknownTag:
            cancelExit()
            handle(outcome)
        // Time ran out during the scan, so there is nothing left to unlock.
        case .readyToStart, .sessionActive: refresh()
        }
    }

    func requestExit() { perform { state, now in try state.requestExit(now: now) } }
    func cancelExit() { perform { state, _ in state.cancelExit() } }
    func submitReason(_ text: String) { perform { state, now in try state.submitReason(text, now: now) } }

    func confirmExit() {
        do {
            _ = try services.coordinator.confirmExit()
            CompletionReminder.cancel()
        } catch {
            report(error)
        }
        refresh()
    }

    func emergencyRelease() {
        do {
            try services.coordinator.emergencyRelease()
            CompletionReminder.cancel()
        } catch {
            message = "Your apps are unblocked, but Sprout could not save the change. \(error.localizedDescription)"
            return
        }
        refresh()
    }

    // MARK: Helpers

    private func scan(prompt: String) async -> String? {
        guard !isScanning else { return nil }
        isScanning = true
        defer { isScanning = false }
        do {
            return try await services.scanner.scan(prompt: prompt)
        } catch ScanError.cancelled {
            return nil
        } catch {
            report(error)
            return nil
        }
    }

    @discardableResult
    private func perform<T>(_ change: (inout SproutState, Moment) throws -> T) -> T? {
        do {
            let (result, new) = try services.coordinator.update { state, now in
                let result = try change(&state, now)
                return (result, state)
            }
            show(new)
            return result
        } catch {
            report(error)
            return nil
        }
    }

    private func report(_ error: Error) {
        switch error as? SproutError {
        case .nothingSelected: message = "Choose your apps in Settings first."
        case .noTagPaired: message = "Pair a sticker first."
        case .invalidDuration: message = "Choose between 15 minutes and 12 hours."
        case .lockedDuringSession: message = "Settings are locked until your session ends."
        case .reasonTooShort: message = "Please write a few more words."
        case .commitmentUnavailable: message = "That level is not available yet."
        case .noActiveSession, .noExitRequested, .exitNotReady: refresh()
        case nil: message = error.localizedDescription
        }
    }
}
