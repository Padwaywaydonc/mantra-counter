import Foundation

/// Spots a quick double or triple tap on the ring, the gesture that starts or ends a meditation.
///
/// Every gap between the taps must be short. Measured on the ring: deliberate quick taps
/// arrive 0.2–0.4 s apart, mantra pace is about one tap per second. The first version used a
/// 1.2 s window for all three taps, which normal tapping sometimes filled by accident.
struct QuickTapDetector {
    enum Gesture: String, CaseIterable {
        case off, double, triple

        var taps: Int { self == .double ? 2 : 3 }
    }

    static let gestureKey = "meditationGesture"
    static let defaultMaxGap: TimeInterval = 0.45

    var gesture: Gesture
    var maxGap: TimeInterval

    private var count = 0
    private var lastTap: TimeInterval?

    init(gesture: Gesture, maxGap: TimeInterval = QuickTapDetector.defaultMaxGap) {
        self.gesture = gesture
        self.maxGap = maxGap
    }

    static var saved: Gesture {
        UserDefaults.standard.string(forKey: gestureKey).flatMap(Gesture.init(rawValue:)) ?? .double
    }

    /// Returns true when this tap completes the gesture.
    mutating func tap(at time: TimeInterval) -> Bool {
        guard gesture != .off else { return false }
        if let last = lastTap, time - last <= maxGap {
            count += 1
        } else {
            count = 1
        }
        lastTap = time
        guard count >= gesture.taps else { return false }
        count = 0
        lastTap = nil
        return true
    }
}
