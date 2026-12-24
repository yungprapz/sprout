import Foundation

public enum SproutError: Error, Equatable {
    case invalidDuration
    case noTagPaired
    case nothingSelected
    case commitmentUnavailable
    case lockedDuringSession
    case noActiveSession
    case noExitRequested
    case reasonTooShort
    case exitNotReady
}

/// Proof that a session start came from a tap. Only `SproutState` creates one.
public struct StartPermit: Equatable, Sendable {
    init() {}
}

public enum ScanOutcome: Equatable, Sendable {
    case unknownTag
    case readyToStart(StartPermit)
    /// A tap during a session. It never ends the session.
    case sessionActive
    case exitScanAccepted
}

/// All persisted data and every rule for changing it. Each method is a plain
/// state transition with the time passed in; side effects live in
/// `SessionCoordinator`.
public struct SproutState: Codable, Equatable, Sendable {
    public private(set) var schemaVersion = 1
    public private(set) var tags: [RegisteredTag] = []
    public private(set) var preferences = Preferences()
    public private(set) var activeSession: FocusSession?
    public private(set) var history: [SessionRecord] = []
    public var hasCompletedOnboarding = false

    public init() {}

    // MARK: Setup

    public mutating func pair(tagID: String, name: String, now: Moment) throws {
        try requireUnlocked()
        if let index = tags.firstIndex(where: { $0.id == tagID }) {
            tags[index].name = name
        } else {
            tags.append(RegisteredTag(id: tagID, name: name, pairedAt: now.wall))
        }
    }

    public mutating func unpair(tagID: String) throws {
        try requireUnlocked()
        tags.removeAll { $0.id == tagID }
    }

    public mutating func setPreferences(_ new: Preferences) throws {
        try requireUnlocked()
        guard new.commitment.isAvailable else { throw SproutError.commitmentUnavailable }
        preferences = new
    }

    private func requireUnlocked() throws {
        if activeSession != nil { throw SproutError.lockedDuringSession }
    }

    // MARK: Scanning and starting

    public mutating func handleScan(tagID: String, now: Moment) -> ScanOutcome {
        reconcile(now: now)
        guard tags.contains(where: { $0.id == tagID }) else { return .unknownTag }
        guard var session = activeSession else { return .readyToStart(StartPermit()) }
        guard var request = session.exitRequest, request.scannedAt == nil else { return .sessionActive }
        let elapsed = session.elapsed(at: now)
        request.scannedAt = elapsed
        if !session.commitment.requiresReason { request.coolingOffStartedAt = elapsed }
        session.exitRequest = request
        activeSession = session
        return .exitScanAccepted
    }

    /// A Shortcuts automation cannot prove which sticker was tapped, so this
    /// path may start a session and is never accepted for an exit.
    public mutating func handleShortcutTap(now: Moment) -> ScanOutcome {
        reconcile(now: now)
        if tags.isEmpty { return .unknownTag }
        return activeSession == nil ? .readyToStart(StartPermit()) : .sessionActive
    }

    /// Starts a session, or returns the running one unchanged.
    public mutating func start(_ permit: StartPermit, duration: TimeInterval, intention: String? = nil,
                               now: Moment) throws -> (session: FocusSession, isNew: Bool) {
        reconcile(now: now)
        if let activeSession { return (activeSession, false) }
        guard !tags.isEmpty else { throw SproutError.noTagPaired }
        guard (SproutRules.minimumDuration...SproutRules.maximumDuration).contains(duration) else {
            throw SproutError.invalidDuration
        }
        guard let selection = preferences[selectionFor: preferences.mode], selection.itemCount > 0 else {
            throw SproutError.nothingSelected
        }
        let session = FocusSession(
            id: UUID(), startedAt: now.wall, duration: duration,
            plan: RestrictionPlan(mode: preferences.mode, selection: selection,
                                  blockAppInstallation: preferences.blockAppInstallation),
            commitment: preferences.commitment, intention: intention, exitRequest: nil, anchor: now, elapsedAtAnchor: 0)
        activeSession = session
        return (session, true)
    }

    /// Undoes a start whose restrictions could not be switched on.
    mutating func discardSession(id: UUID) {
        if activeSession?.id == id { activeSession = nil }
    }

    // MARK: Completion

    /// Brings the state up to date with the clock. Safe to call at any time and
    /// any number of times: a session is recorded once.
    ///
    /// - Parameter tolerance: treat a session with at most this long left as
    ///   finished, for system callbacks that arrive marginally early.
    @discardableResult
    public mutating func reconcile(now: Moment, tolerance: TimeInterval = 0) -> SessionRecord? {
        guard var session = activeSession else { return nil }
        if session.remaining(at: now) <= tolerance {
            return close(session, outcome: .completed, focused: session.duration, reason: nil, now: now)
        }
        if !now.isSameBoot(as: session.anchor) {
            session.elapsedAtAnchor = session.elapsed(at: now)
            session.anchor = now
        }
        if session.exitStage(at: now) == .expired { session.exitRequest = nil }
        activeSession = session
        return nil
    }

    // MARK: Early exit

    public mutating func requestExit(now: Moment) throws {
        reconcile(now: now)
        guard var session = activeSession else { throw SproutError.noActiveSession }
        guard session.exitRequest == nil else { return }
        session.exitRequest = ExitRequest(requestedAt: session.elapsed(at: now))
        activeSession = session
    }

    public mutating func cancelExit() {
        activeSession?.exitRequest = nil
    }

    public mutating func submitReason(_ text: String, now: Moment) throws {
        reconcile(now: now)
        guard var session = activeSession else { throw SproutError.noActiveSession }
        guard session.exitStage(at: now) == .awaitingReason else { throw SproutError.exitNotReady }
        let reason = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard reason.count >= SproutRules.minimumReasonLength else { throw SproutError.reasonTooShort }
        let elapsed = session.elapsed(at: now)
        session.exitRequest?.reason = reason
        session.exitRequest?.coolingOffStartedAt = elapsed
        activeSession = session
    }

    @discardableResult
    public mutating func confirmExit(now: Moment) throws -> SessionRecord {
        // If time ran out first, the person kept their commitment.
        if let completed = reconcile(now: now) { return completed }
        guard let session = activeSession else { throw SproutError.noActiveSession }
        guard let stage = session.exitStage(at: now) else { throw SproutError.noExitRequested }
        guard stage == .readyToConfirm else { throw SproutError.exitNotReady }
        return close(session, outcome: .endedEarly, focused: session.elapsed(at: now),
                     reason: session.exitRequest?.reason, now: now)
    }

    /// Ends the session with no sticker, reason or wait.
    @discardableResult
    public mutating func emergencyRelease(now: Moment) -> SessionRecord? {
        if let completed = reconcile(now: now) { return completed }
        guard let session = activeSession else { return nil }
        return close(session, outcome: .emergency, focused: session.elapsed(at: now), reason: nil, now: now)
    }

    private mutating func close(_ session: FocusSession, outcome: SessionOutcome, focused: TimeInterval,
                                reason: String?, now: Moment) -> SessionRecord {
        // A session that finished while the app was closed is dated to when it
        // finished, not to when the app noticed, so streak days stay right.
        let overrun = outcome == .completed
            ? max(0, session.elapsedAtAnchor + now.elapsed(since: session.anchor) - session.duration) : 0
        let record = SessionRecord(
            id: session.id, startedAt: session.startedAt, endedAt: now.wall.addingTimeInterval(-overrun),
            plannedDuration: session.duration, focusedDuration: focused, mode: session.plan.mode,
            commitment: session.commitment, outcome: outcome, reason: reason,
            intention: session.intention)
        history.append(record)
        activeSession = nil
        return record
    }
}
