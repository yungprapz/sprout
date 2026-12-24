import Foundation
import SproutCore

/// Whether taps and blocking are real. Simulated and native sessions are saved
/// in separate places, so practice never counts towards a real streak.
enum RuntimeMode {
    case native, simulated

    static let toggleKey = "simulateHardware"

    static var current: RuntimeMode {
        #if targetEnvironment(simulator)
        return .simulated // No NFC or Screen Time enforcement in the Simulator.
        #elseif DEBUG
        return UserDefaults.standard.bool(forKey: toggleKey) ? .simulated : .native
        #else
        return .native
        #endif
    }
}

@MainActor
protocol TagScanner {
    /// Returns the sticker's identifier.
    func scan(prompt: String) async throws -> String
}

@MainActor
protocol ScreenTimeAuthorizer {
    /// Shows the system prompt if needed and returns at once if already allowed.
    func request() async throws
    /// True only when access is known to have been refused or removed.
    var isDenied: Bool { get }
}

@MainActor
struct Services {
    let mode: RuntimeMode
    let coordinator: SessionCoordinator
    let clock: SproutClock
    let scanner: TagScanner
    let authorizer: ScreenTimeAuthorizer
    /// A plain description of the blocking in force, for troubleshooting.
    let blockingReport: () -> String

    static func make() throws -> Services {
        switch RuntimeMode.current {
        case .native:
            return Services(mode: .native, coordinator: try NativeEnforcement.makeCoordinator(), clock: SystemClock(),
                            scanner: NFCTagScanner(), authorizer: NativeAuthorizer(),
                            blockingReport: { NativeRestrictor().report })
        case .simulated:
            return try Simulation.makeServices()
        }
    }
}
