import Foundation

/// Spots three quick ring taps, the gesture that starts or ends a meditation.
///
/// Measured on the ring in tasbih mode: mantra pace is about 1 tap per second
/// (3 taps ≈ 2 s), three deliberate quick taps take 0.65 s on a PC. On iPhone the
/// reports arrive with some delay, so the window is 1.2 s.
struct TripleTapDetector {
    static let taps = 3
    var window: TimeInterval = 1.2

    private var recent: [TimeInterval] = []

    /// Returns true when this tap completes a triple tap.
    mutating func tap(at time: TimeInterval) -> Bool {
        recent = (recent + [time]).filter { time - $0 <= window }
        guard recent.count >= Self.taps else { return false }
        recent.removeAll()
        return true
    }
}
