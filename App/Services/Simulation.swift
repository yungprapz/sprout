import Foundation
import SproutCore

// Stand-ins for NFC and Screen Time. Nothing in this file blocks an app.

enum Simulation {
    static let presentUnknownTagKey = "simulateUnknownTag"
    static let sampleApps = ["Phone", "Messages", "WhatsApp", "Camera", "Maps", "Calendar", "Games", "Social", "Video"]

    @MainActor
    static func makeServices() throws -> Services {
        let directory = URL.applicationSupportDirectory.appendingPathComponent("SproutSimulated")
        if ProcessInfo.processInfo.arguments.contains("-resetSimulation") {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults.standard.removeObject(forKey: SimulatedClock.key)
            UserDefaults.standard.removeObject(forKey: presentUnknownTagKey)
        }
        let clock = SimulatedClock()
        let coordinator = SessionCoordinator(store: try StateStore(directory: directory),
                                             restrictor: SimulatedRestrictor(), scheduler: SimulatedScheduler(),
                                             clock: clock)
        return Services(mode: .simulated, coordinator: coordinator, clock: clock,
                        scanner: SimulatedScanner(), authorizer: SimulatedAuthorizer(),
                        blockingReport: { "Simulated: nothing is blocked" })
    }
}

/// The real clock plus an offset, so a session can be fast-forwarded.
struct SimulatedClock: SproutClock {
    static let key = "simulatedClockOffset"

    func now() -> Moment {
        let offset = UserDefaults.standard.double(forKey: Self.key)
        var moment = SystemClock().now()
        moment.wall += offset
        moment.monotonic += offset
        return moment
    }

    static func advance(_ seconds: TimeInterval) {
        UserDefaults.standard.set(UserDefaults.standard.double(forKey: key) + seconds, forKey: key)
    }
}

struct SimulatedRestrictor: Restrictor {
    func apply(_ plan: RestrictionPlan) throws {}
    func clear() {}
}

struct SimulatedScheduler: EndScheduler {
    func ensureScheduled(end: Date, now: Date) throws {}
    func cancel() {}
}

struct SimulatedAuthorizer: ScreenTimeAuthorizer {
    func request() async throws {}
    var isDenied: Bool { false }
}

struct SimulatedScanner: TagScanner {
    func scan(prompt: String) async throws -> String {
        try await Task.sleep(for: .milliseconds(300))
        return UserDefaults.standard.bool(forKey: Simulation.presentUnknownTagKey) ? "UNKNOWN" : "SIMULATED"
    }
}
