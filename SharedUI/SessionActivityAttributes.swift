import ActivityKit
import Foundation
import SproutCore

/// What the Lock Screen countdown shows.
struct SessionActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        /// As of the last time Sprout was open. iOS runs the countdown by
        /// itself, but redraws the plant only when Sprout updates it.
        var growth: Double
    }

    let sessionID: UUID
    let plant: Plant
    let title: String
    let summary: String
}
