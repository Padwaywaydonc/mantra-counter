import Foundation

/// Spots three quick ring taps, the gesture that starts or ends a meditation.
///
/// Measured on the ring in tasbih mode: mantra pace is about 1 tap per second,
/// three deliberate quick taps take about 0.65 s.
struct TripleTapDetector {
    static let taps = 3
    var window: TimeInterval = 0.8

    private var recent: [TimeInterval] = []

    /// Returns true when this tap completes a triple tap.
    mutating func tap(at time: TimeInterval) -> Bool {
        recent = (recent + [time]).filter { time - $0 <= window }
        guard recent.count >= Self.taps else { return false }
        recent.removeAll()
        return true
    }
}
