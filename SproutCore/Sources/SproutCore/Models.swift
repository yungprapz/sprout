import Foundation

public enum RestrictionMode: String, Codable, CaseIterable, Sendable {
    case essentialsOnly
    case noEntertainment
    case custom
}

public enum CommitmentLevel: String, Codable, CaseIterable, Sendable {
    case standard
    case committed
    /// Partner notification needs a backend, so this level is not selectable
    /// until Phase 2. See `isAvailable`.
    case accountability

    public var requiresReason: Bool { self != .standard }

    public var coolingOff: TimeInterval {
        switch self {
        case .standard: return 0
        case .committed: return 5 * 60
        case .accountability: return 10 * 60
        }
    }

    public var isAvailable: Bool { self != .accountability }
}

/// A paired sticker, identified by the chip's factory-set UID.
public struct RegisteredTag: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var pairedAt: Date

    public init(id: String, name: String, pairedAt: Date) {
        self.id = id
        self.name = name
        self.pairedAt = pairedAt
    }
}

/// The user's app choices for one mode. `data` is opaque here: on iOS it is an
/// encoded `FamilyActivitySelection`, whose tokens the app cannot read either.
public struct AppSelection: Codable, Equatable, Sendable {
    public var data: Data
    public var itemCount: Int

    public init(data: Data, itemCount: Int) {
        self.data = data
        self.itemCount = itemCount
    }
}

public struct Preferences: Codable, Equatable, Sendable {
    public var mode: RestrictionMode = .essentialsOnly
    public var commitment: CommitmentLevel = .committed
    public var blockAppInstallation = false
    public var essentials: AppSelection?
    public var entertainment: AppSelection?
    public var custom: AppSelection?
    /// Apps blocked by name in Essentials Only, for any iOS lets through the
    /// general block.
    public var alwaysBlocked: AppSelection?
    /// Minutes after midnight for the daily reminder, or `nil` for none.
    public var reminderMinute: Int?

    public init() {}

    public subscript(selectionFor mode: RestrictionMode) -> AppSelection? {
        get {
            switch mode {
            case .essentialsOnly: return essentials
            case .noEntertainment: return entertainment
            case .custom: return custom
            }
        }
        set {
            switch mode {
            case .essentialsOnly: essentials = newValue
            case .noEntertainment: entertainment = newValue
            case .custom: custom = newValue
            }
        }
    }

    /// What to block with these choices. Throws if nothing was chosen.
    func plan() throws -> RestrictionPlan {
        guard let selection = self[selectionFor: mode], selection.itemCount > 0 else {
            throw SproutError.nothingSelected
        }
        return RestrictionPlan(mode: mode, selection: selection,
                               alwaysBlocked: mode == .essentialsOnly ? alwaysBlocked : nil,
                               blockAppInstallation: blockAppInstallation)
    }
}

/// Everything needed to enforce a session, frozen when the session starts.
public struct RestrictionPlan: Codable, Equatable, Sendable {
    public var mode: RestrictionMode
    public var selection: AppSelection
    public var alwaysBlocked: AppSelection?
    public var blockAppInstallation: Bool

    public init(mode: RestrictionMode, selection: AppSelection, alwaysBlocked: AppSelection? = nil,
                blockAppInstallation: Bool) {
        self.mode = mode
        self.selection = selection
        self.alwaysBlocked = alwaysBlocked
        self.blockAppInstallation = blockAppInstallation
    }
}

/// Progress through the early exit steps. Times are seconds into the session,
/// not dates, so changing the clock does not shorten the cooling-off period.
public struct ExitRequest: Codable, Equatable, Sendable {
    public var requestedAt: TimeInterval
    public var scannedAt: TimeInterval?
    public var reason: String?
    public var coolingOffStartedAt: TimeInterval?
}

public enum ExitStage: Equatable, Sendable {
    case awaitingScan
    case awaitingReason
    case coolingOff(remaining: TimeInterval)
    case readyToConfirm
    case expired
}

public struct FocusSession: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var startedAt: Date
    public var duration: TimeInterval
    public var plan: RestrictionPlan
    public var commitment: CommitmentLevel
    /// What the person said this time is for, shown back to them later.
    public var intention: String?
    public var exitRequest: ExitRequest?

    /// Elapsed time is `elapsedAtAnchor` plus the time since `anchor`. The
    /// anchor moves only when the device has rebooted.
    var anchor: Moment
    var elapsedAtAnchor: TimeInterval

    public func elapsed(at now: Moment) -> TimeInterval {
        min(duration, elapsedAtAnchor + now.elapsed(since: anchor))
    }

    public func remaining(at now: Moment) -> TimeInterval {
        duration - elapsed(at: now)
    }

    /// When the session ends according to the wall clock as it reads now.
    public func expectedEnd(at now: Moment) -> Date {
        now.wall.addingTimeInterval(remaining(at: now))
    }

    public func exitStage(at now: Moment) -> ExitStage? {
        guard let request = exitRequest else { return nil }
        guard request.scannedAt != nil else { return .awaitingScan }
        guard let started = request.coolingOffStartedAt else { return .awaitingReason }
        let waited = elapsed(at: now) - started
        if waited < commitment.coolingOff {
            return .coolingOff(remaining: commitment.coolingOff - waited)
        }
        return waited < commitment.coolingOff + SproutRules.exitConfirmationWindow ? .readyToConfirm : .expired
    }
}

public enum SessionOutcome: String, Codable, Sendable {
    case completed
    case endedEarly
    /// Ended through emergency recovery. Counted separately from early exits.
    case emergency
}

public struct SessionRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date
    public var plannedDuration: TimeInterval
    public var focusedDuration: TimeInterval
    public var mode: RestrictionMode
    public var commitment: CommitmentLevel
    public var outcome: SessionOutcome
    public var reason: String?
    public var intention: String?

    public init(id: UUID = UUID(), startedAt: Date, endedAt: Date, plannedDuration: TimeInterval,
                focusedDuration: TimeInterval, mode: RestrictionMode = .essentialsOnly,
                commitment: CommitmentLevel = .committed, outcome: SessionOutcome, reason: String? = nil,
                intention: String? = nil) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDuration = plannedDuration
        self.focusedDuration = focusedDuration
        self.mode = mode
        self.commitment = commitment
        self.outcome = outcome
        self.reason = reason
        self.intention = intention
    }
}

public enum SproutRules {
    /// iOS rejects Device Activity schedules under 15 minutes.
    public static let minimumDuration: TimeInterval = 15 * 60
    /// Keeps the hour-and-minute monitoring schedule unambiguous.
    public static let maximumDuration: TimeInterval = 12 * 60 * 60
    public static let presetMinutes = [15, 30, 60, 120, 180, 240]
    public static let streakMinimum: TimeInterval = 30 * 60
    /// Without a limit, someone could arm an exit at the start of a session and
    /// then leave instantly hours later.
    public static let exitConfirmationWindow: TimeInterval = 10 * 60
    public static let minimumReasonLength = 10
    /// Apple allows 50 apps, websites or categories in each list.
    public static let maximumSelection = 50
}
