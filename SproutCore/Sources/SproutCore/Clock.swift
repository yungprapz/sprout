import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// One reading of the device's clocks.
///
/// The wall clock can be changed by the user. The monotonic clock cannot, but
/// it restarts at boot, so `bootID` says whether two readings are comparable.
public struct Moment: Codable, Equatable, Sendable {
    public var wall: Date
    public var monotonic: TimeInterval
    /// `nil` when the platform will not say which boot this is.
    public var bootID: String?

    public init(wall: Date, monotonic: TimeInterval, bootID: String?) {
        self.wall = wall
        self.monotonic = monotonic
        self.bootID = bootID
    }

    /// Seconds since an earlier reading, never negative. Falls back to the wall
    /// clock when the boots cannot be shown to match, because a session that
    /// can never end is worse than one that can be cheated.
    public func elapsed(since earlier: Moment) -> TimeInterval {
        if isSameBoot(as: earlier) {
            return max(0, monotonic - earlier.monotonic)
        }
        return max(0, wall.timeIntervalSince(earlier.wall))
    }

    func isSameBoot(as other: Moment) -> Bool {
        guard let bootID, let otherID = other.bootID else { return false }
        return bootID == otherID
    }
}

public protocol SproutClock: Sendable {
    func now() -> Moment
}

public struct SystemClock: SproutClock {
    public init() {}

    public func now() -> Moment {
        Moment(wall: Date(), monotonic: Self.monotonicSeconds(), bootID: Self.bootID())
    }

    /// Both clocks keep counting while the device sleeps.
    private static func monotonicSeconds() -> TimeInterval {
        var time = timespec()
        #if canImport(Darwin)
        clock_gettime(CLOCK_MONOTONIC_RAW, &time)
        #else
        clock_gettime(CLOCK_BOOTTIME, &time)
        #endif
        return TimeInterval(time.tv_sec) + TimeInterval(time.tv_nsec) / 1_000_000_000
    }

    private static func bootID() -> String? {
        #if canImport(Darwin)
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
        #else
        return try? String(contentsOfFile: "/proc/sys/kernel/random/boot_id", encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        #endif
    }
}
