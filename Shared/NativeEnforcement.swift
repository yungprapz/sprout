import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
import SproutCore

// Real Screen Time integration, compiled into the app and the monitor
// extension. Nothing in this file is simulated.

enum NativeEnforcementError: LocalizedError {
    case missingAppGroup
    case nothingSelected

    var errorDescription: String? {
        switch self {
        case .missingAppGroup: return "Sprout cannot reach its shared storage. Check the App Group in the build settings."
        case .nothingSelected: return "Choose at least one app first."
        }
    }
}

enum NativeEnforcement {
    static func makeCoordinator() throws -> SessionCoordinator {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "SproutAppGroup") as? String,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { throw NativeEnforcementError.missingAppGroup }
        return SessionCoordinator(store: try StateStore(directory: container.appendingPathComponent("Sprout")),
                                  restrictor: NativeRestrictor(), scheduler: NativeEndScheduler(),
                                  clock: SystemClock())
    }
}

struct NativeRestrictor: Restrictor {
    /// Settings persist in the system, so blocking continues after the app is
    /// closed or the device restarts.
    private let store = ManagedSettingsStore(named: .init("sprout.session"))

    func apply(_ plan: RestrictionPlan) throws {
        let selection = try JSONDecoder().decode(FamilyActivitySelection.self, from: plan.selection.data)
        switch plan.mode {
        case .essentialsOnly:
            // An empty list would block everything, Messages included.
            guard !selection.applicationTokens.isEmpty else { throw NativeEnforcementError.nothingSelected }
            store.shield.applications = nil
            store.shield.webDomains = nil
            store.shield.applicationCategories = .all(except: selection.applicationTokens)
            store.shield.webDomainCategories = .all(except: selection.webDomainTokens)
        case .noEntertainment, .custom:
            let categories = selection.categoryTokens
            store.shield.applications = selection.applicationTokens
            store.shield.webDomains = selection.webDomainTokens
            store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
            store.shield.webDomainCategories = categories.isEmpty ? nil : .specific(categories)
        }
        store.application.denyAppRemoval = true
        store.application.denyAppInstallation = plan.blockAppInstallation ? true : nil
        store.dateAndTime.requireAutomaticDateAndTime = true
    }

    func clear() { store.clearAllSettings() }

    /// What iOS says is in force, read back rather than assumed.
    var report: String {
        let categories: String
        switch store.shield.applicationCategories {
        case .all(let except)?: categories = "all except \(except.count) apps"
        case .specific(let chosen, let except)?: categories = "\(chosen.count) categories except \(except.count) apps"
        case ShieldSettings.ActivityCategoryPolicy.none?: categories = "explicitly none"
        case nil: categories = "not set"
        @unknown default: categories = "unknown"
        }
        return """
            Screen Time access: \(AuthorizationCenter.shared.authorizationStatus)
            Blocked categories: \(categories)
            Blocked apps: \(store.shield.applications?.count ?? 0)
            App deletion blocked: \(store.application.denyAppRemoval == true ? "yes" : "no")
            """
    }
}

struct NativeEndScheduler: EndScheduler {
    private static let main = DeviceActivityName("sprout.session")
    /// End callbacks are sometimes missed, so a second one follows a minute later.
    private static let backup = DeviceActivityName("sprout.session.backup")

    private let center = DeviceActivityCenter()

    func ensureScheduled(end: Date, now: Date) throws {
        try ensure(Self.main, end: end, now: now)
        try ensure(Self.backup, end: end.addingTimeInterval(60), now: now)
    }

    func cancel() {
        let ours = center.activities.filter { $0 == Self.main || $0 == Self.backup }
        if !ours.isEmpty { center.stopMonitoring(ours) }
    }

    private func ensure(_ name: DeviceActivityName, end: Date, now: Date) throws {
        let window = MonitorWindow(now: now, sessionEnd: end)
        if center.activities.contains(name), let current = center.schedule(for: name),
           window.endMatches(current.intervalEnd) { return }
        try center.startMonitoring(name, during: DeviceActivitySchedule(
            intervalStart: window.start, intervalEnd: window.end, repeats: false))
    }
}
