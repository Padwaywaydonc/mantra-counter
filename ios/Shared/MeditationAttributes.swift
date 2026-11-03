import ActivityKit
import Foundation

/// The meditation shown on the lock screen and in the Dynamic Island while sitting.
/// Shared by the app (which starts and updates it) and the widget extension (which draws it).
struct MeditationAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var end: Date
        /// Mantras counted since the meditation began.
        var mantras: Int
    }

    var start: Date
}

/// Prostrations in progress, shown on the lock screen while they are being counted.
struct ProstrationAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var count: Int
    }

    var goal: Int
}
