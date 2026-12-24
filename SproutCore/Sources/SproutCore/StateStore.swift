import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// The state on disk, shared by the app and its extensions.
///
/// Every read-modify-write runs under an exclusive file lock, because the
/// monitor extension is a separate process that can wake at any moment.
/// Transactions must not be nested: the inner one would wait forever.
public final class StateStore: @unchecked Sendable {
    public final class Transaction {
        public var state: SproutState
        /// The previous file could not be decoded and was set aside.
        public let recoveredFromCorruption: Bool
        private let write: (SproutState) throws -> Void

        init(state: SproutState, recovered: Bool, write: @escaping (SproutState) throws -> Void) {
            self.state = state
            recoveredFromCorruption = recovered
            self.write = write
        }

        /// Writes now rather than at the end of the transaction.
        public func commit() throws { try write(state) }
    }

    public struct LockError: Error {}

    private let directory: URL
    private var file: URL { directory.appendingPathComponent("state.json") }

    public init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Runs `body` with the current state and saves the result. If `body`
    /// throws, only what it committed itself is kept.
    public func transaction<T>(_ body: (Transaction) throws -> T) throws -> T {
        let descriptor = open(directory.appendingPathComponent("state.lock").path, O_CREAT | O_RDWR, 0o600)
        guard descriptor >= 0 else { throw LockError() }
        defer { close(descriptor) }
        while flock(descriptor, LOCK_EX) != 0 {
            guard errno == EINTR else { throw LockError() }
        }
        defer { flock(descriptor, LOCK_UN) }

        let (state, recovered) = try load()
        let transaction = Transaction(state: state, recovered: recovered, write: save)
        let result = try body(transaction)
        if transaction.state != state || recovered { try transaction.commit() }
        return result
    }

    private func load() throws -> (SproutState, recovered: Bool) {
        guard FileManager.default.fileExists(atPath: file.path) else { return (SproutState(), false) }
        // A read failure is thrown, not treated as corruption: the file may
        // only be unavailable until the first unlock after a restart.
        let data = try Data(contentsOf: file)
        do {
            return (try JSONDecoder().decode(SproutState.self, from: data), false)
        } catch {
            let aside = directory.appendingPathComponent("state.corrupt.json")
            try? FileManager.default.removeItem(at: aside)
            try FileManager.default.moveItem(at: file, to: aside)
            return (SproutState(), true)
        }
    }

    private func save(_ state: SproutState) throws {
        let data = try JSONEncoder().encode(state)
        #if os(iOS)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }
}
