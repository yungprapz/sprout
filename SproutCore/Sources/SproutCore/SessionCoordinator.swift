import Foundation

/// Blocks and unblocks apps. Both calls must be safe to repeat.
public protocol Restrictor {
    func apply(_ plan: RestrictionPlan) throws
    func clear()
}

/// Asks the system to wake Sprout when a session ends.
public protocol EndScheduler {
    /// Does nothing if a schedule with this end is already in place.
    func ensureScheduled(end: Date, now: Date) throws
    func cancel()
}

/// Applies state changes and keeps the device's restrictions in line with them.
///
/// The app and the monitor extension each build one over the same store. All
/// effects run inside the store's lock so that a stale process cannot put
/// restrictions back after another process has lifted them.
public final class SessionCoordinator {
    private let store: StateStore
    private let restrictor: Restrictor
    private let scheduler: EndScheduler
    private let clock: SproutClock

    public init(store: StateStore, restrictor: Restrictor, scheduler: EndScheduler, clock: SproutClock) {
        self.store = store
        self.restrictor = restrictor
        self.scheduler = scheduler
        self.clock = clock
    }

    public struct Snapshot {
        public let state: SproutState
        /// Set when restrictions should be on but could not be enforced.
        public let enforcementError: Error?
        public let recoveredFromCorruption: Bool
    }

    /// Finishes an elapsed session, then makes the device match the state.
    /// Called on launch, on returning to the foreground, and by the extension.
    public func converge(tolerance: TimeInterval = 0) throws -> Snapshot {
        try store.transaction { tx in
            let now = clock.now()
            tx.state.reconcile(now: now, tolerance: tolerance)
            var failure: Error?
            if let session = tx.state.activeSession {
                do {
                    try enforce(session, now: now)
                } catch {
                    failure = error
                }
            } else {
                try tx.commit()
                lift()
            }
            return Snapshot(state: tx.state, enforcementError: failure,
                            recoveredFromCorruption: tx.recoveredFromCorruption)
        }
    }

    /// Runs a change that has no effect on restrictions.
    public func update<T>(_ change: (inout SproutState, Moment) throws -> T) throws -> T {
        try store.transaction { try change(&$0.state, clock.now()) }
    }

    public func start(_ permit: StartPermit, duration: TimeInterval,
                      intention: String? = nil) throws -> FocusSession {
        try store.transaction { tx in
            let now = clock.now()
            let (session, isNew) = try tx.state.start(permit, duration: duration, intention: intention, now: now)
            guard isNew else { return session }
            // Saved first: if the app dies here, the next launch finishes the job.
            try tx.commit()
            do {
                try enforce(session, now: now)
            } catch {
                lift()
                tx.state.discardSession(id: session.id)
                try tx.commit()
                throw error
            }
            return session
        }
    }

    /// Blocks apps with the current preferences and no session, for setup. The
    /// next `converge` lifts it, since no session is active.
    public func beginRestrictionTest() throws {
        try store.transaction { tx in
            guard tx.state.activeSession == nil else { throw SproutError.lockedDuringSession }
            let preferences = tx.state.preferences
            guard let selection = preferences[selectionFor: preferences.mode], selection.itemCount > 0 else {
                throw SproutError.nothingSelected
            }
            do {
                try restrictor.apply(RestrictionPlan(mode: preferences.mode, selection: selection,
                                                     blockAppInstallation: false))
            } catch {
                restrictor.clear()
                throw error
            }
        }
    }

    public func confirmExit() throws -> SessionRecord {
        try store.transaction { tx in
            let record = try tx.state.confirmExit(now: clock.now())
            try tx.commit()
            lift()
            return record
        }
    }

    /// Lifts restrictions even if the state cannot be read or written.
    public func emergencyRelease() throws {
        defer { lift() }
        try store.transaction { tx in
            _ = tx.state.emergencyRelease(now: clock.now())
        }
    }

    private func enforce(_ session: FocusSession, now: Moment) throws {
        // The end is scheduled before anything is blocked, so a failure cannot
        // leave apps blocked with nothing set to unblock them.
        try scheduler.ensureScheduled(end: session.expectedEnd(at: now), now: now.wall)
        try restrictor.apply(session.plan)
    }

    private func lift() {
        restrictor.clear()
        scheduler.cancel()
    }
}
