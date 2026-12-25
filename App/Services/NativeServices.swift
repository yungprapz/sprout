import CoreNFC
import FamilyControls
import Foundation
import UserNotifications

struct NativeAuthorizer: ScreenTimeAuthorizer {
    func request() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
    }

    // The status can read as undetermined just after launch, so only an
    // explicit denial is reported.
    var isDenied: Bool { AuthorizationCenter.shared.authorizationStatus == .denied }
}

enum ScanError: LocalizedError {
    case unavailable, unsupportedTag, cancelled

    var errorDescription: String? {
        switch self {
        case .unavailable: return "This iPhone cannot read NFC stickers right now."
        case .unsupportedTag: return "That sticker is not a type Sprout can read."
        case .cancelled: return nil
        }
    }
}

/// Reads the factory-set UID of an NTAG sticker through the system scan sheet.
final class NFCTagScanner: NSObject, TagScanner {
    private var session: NFCTagReaderSession?
    private var continuation: CheckedContinuation<String, Error>?

    func scan(prompt: String) async throws -> String {
        guard NFCTagReaderSession.readingAvailable, continuation == nil,
              let session = NFCTagReaderSession(pollingOption: .iso14443, delegate: self, queue: .main)
        else { throw ScanError.unavailable }
        self.session = session
        session.alertMessage = prompt
        return try await withCheckedThrowingContinuation {
            continuation = $0
            session.begin()
        }
    }

    private func finish(_ result: Result<String, Error>) {
        continuation?.resume(with: result)
        continuation = nil
        session = nil
    }
}

// Callbacks arrive on the main queue, as requested above.
extension NFCTagScanner: NFCTagReaderSessionDelegate {
    nonisolated func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        MainActor.assumeIsolated {
            let cancelled = (error as? NFCReaderError)?.code == .readerSessionInvalidationErrorUserCanceled
            finish(.failure(cancelled ? ScanError.cancelled : error))
        }
    }

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        MainActor.assumeIsolated {
            guard tags.count == 1, case .miFare(let tag) = tags[0] else {
                session.invalidate(errorMessage: "Hold one Sprout sticker near the top of your iPhone.")
                return finish(.failure(ScanError.unsupportedTag))
            }
            let identifier = tag.identifier.map { String(format: "%02X", $0) }.joined()
            session.alertMessage = "Got it."
            session.invalidate()
            finish(.success(identifier))
        }
    }
}

/// A reminder that opens the app at the end of a session. Opening the app also
/// lifts restrictions, which covers a missed system callback.
enum CompletionReminder {
    private static let identifier = "sprout.complete"

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func schedule(after seconds: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = "Your focus session is complete"
        content.body = "Nicely done. Your apps are ready when you are."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
