import Foundation

/// Counts full prostrations from the ring's accelerometer.
///
/// The ring only sees which way gravity pulls, so a prostration is a sequence of
/// two hand poses: *upright* (standing, hands joined or arm hanging) and then
/// *lying* (stretched out, arms forward on the floor), held still for a moment.
/// Requiring "upright first" keeps a hand resting on a desk from counting.
///
/// Poses and tolerances come from a recording of 8 full prostrations (2 Nov 2026):
/// 6 found, none in the tap, waving or hold recordings. Needs about 3 or more fresh
/// readings per second; at 1 per second some are missed.
struct ProstrationDetector {
    static let uprightPose = Vector3(x: -320, y: 400, z: 40)
    static let lyingPose = Vector3(x: -490, y: 60, z: -150)

    var uprightTolerance = 35.0
    var lyingTolerance = 30.0
    /// The lying pose has to be held this long.
    var hold: TimeInterval = 0.5
    /// Lying only counts if the hand was upright this recently.
    var maxDescent: TimeInterval = 12

    private var uprightAt: TimeInterval?
    private var lyingSince: TimeInterval?
    private var countedThisLie = false

    mutating func reset() {
        uprightAt = nil
        lyingSince = nil
        countedThisLie = false
    }

    /// Returns true when this reading completes a prostration.
    mutating func feed(_ reading: Vector3, at time: TimeInterval) -> Bool {
        let toUpright = reading.angle(to: Self.uprightPose)
        let toLying = reading.angle(to: Self.lyingPose)

        if toUpright < uprightTolerance && toUpright < toLying {
            uprightAt = time
            if countedThisLie {
                countedThisLie = false   // stood up again: ready for the next one
                lyingSince = nil
            }
        }

        guard toLying < lyingTolerance && toLying < toUpright else {
            if !countedThisLie { lyingSince = nil }
            return false
        }
        let since = lyingSince ?? time
        lyingSince = since
        guard !countedThisLie, let upright = uprightAt,
              time - since >= hold, since - upright <= maxDescent else { return false }
        countedThisLie = true
        return true
    }
}

extension Vector3 {
    /// Angle in degrees between two gravity directions.
    func angle(to other: Vector3) -> Double {
        let dot = Double(x * other.x + y * other.y + z * other.z)
        let lengths = magnitude * other.magnitude
        guard lengths > 0 else { return 180 }
        return acos(max(-1, min(1, dot / lengths))) * 180 / .pi
    }
}
