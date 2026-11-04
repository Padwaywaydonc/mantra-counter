import Foundation

/// Counts full prostrations from the ring's accelerometer.
///
/// The ring only feels which way gravity pulls, so a prostration is: leave the *standing*
/// hand pose for a while (kneeling, lying, getting up), then come back to it. One return
/// counts once, and never sooner than `minGap` after the last count.
///
/// Why not the lying pose: on the way down and up the hand passes three or four poses,
/// and counting a pose re-armed on the way counted one prostration many times (seen on
/// 4 Nov: ~150 for 108). Recording of 8 full prostrations: 8 counted (7 at 3 readings/s),
/// none in the tap, waving and hold recordings.
struct ProstrationDetector {
    static let defaultStanding = Vector3(x: -359, y: 334, z: 55)
    static let standingKey = "prostrationStanding"
    static let minGapKey = "prostrationMinGap"

    /// The standing hand pose; set by calibration.
    var standing: Vector3
    /// Within this angle of standing counts as standing again.
    var nearAngle = 35.0
    /// Beyond this angle the hand has left standing.
    var farAngle = 60.0
    /// Time away from standing before a return counts (a real prostration takes seconds).
    var awayMinimum: TimeInterval = 2.0
    /// Standing has to hold this long.
    var backHold: TimeInterval = 0.3
    /// Never two counts closer than this.
    var minGap: TimeInterval

    private var away = false
    private var awaySince: TimeInterval?
    private var backSince: TimeInterval?
    private var lastCount = -TimeInterval.infinity

    init(standing: Vector3 = ProstrationDetector.defaultStanding, minGap: TimeInterval = 3.0) {
        self.standing = standing
        self.minGap = minGap
    }

    /// The calibrated detector (or the defaults).
    static func saved(_ defaults: UserDefaults = .standard) -> ProstrationDetector {
        var detector = ProstrationDetector()
        if let v = defaults.array(forKey: standingKey) as? [Int], v.count == 3 {
            detector.standing = Vector3(x: v[0], y: v[1], z: v[2])
        }
        let gap = defaults.double(forKey: minGapKey)
        if gap > 0 { detector.minGap = gap }
        return detector
    }

    func save(_ defaults: UserDefaults = .standard) {
        defaults.set([standing.x, standing.y, standing.z], forKey: Self.standingKey)
        defaults.set(minGap, forKey: Self.minGapKey)
    }

    mutating func reset() {
        away = false
        awaySince = nil
        backSince = nil
    }

    /// Returns true when this reading completes a prostration.
    mutating func feed(_ reading: Vector3, at time: TimeInterval) -> Bool {
        let angle = reading.angle(to: standing)
        guard away else {
            if angle > farAngle {
                let since = awaySince ?? time
                awaySince = since
                if time - since >= awayMinimum { away = true; backSince = nil }
            } else {
                awaySince = nil
            }
            return false
        }
        guard angle < nearAngle else {
            backSince = nil
            return false
        }
        let since = backSince ?? time
        backSince = since
        guard time - since >= backHold, time - lastCount >= minGap else { return false }
        lastCount = time
        away = false
        awaySince = nil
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

/// Learns one person's way of prostrating: stand still a few seconds (the standing pose),
/// then do a few prostrations (their pace sets the minimum gap).
enum ProstrationCalibration {
    struct Reading {
        let time: TimeInterval
        let value: Vector3
    }

    struct Result {
        let detector: ProstrationDetector
        let found: Int
    }

    /// Average of the readings in the still stand at the start.
    static func standingPose(_ readings: [Reading], from start: TimeInterval, to end: TimeInterval) -> Vector3? {
        let still = readings.filter { $0.time >= start && $0.time <= end }.map(\.value)
        guard still.count >= 3 else { return nil }
        let n = still.count
        return Vector3(x: still.map(\.x).reduce(0, +) / n, y: still.map(\.y).reduce(0, +) / n,
                       z: still.map(\.z).reduce(0, +) / n)
    }

    /// Builds the detector from a calibration recording and counts the prostrations in it.
    static func calibrate(_ readings: [Reading], standingUntil: TimeInterval) -> Result? {
        guard let first = readings.first?.time,
              let pose = standingPose(readings, from: first, to: first + standingUntil) else { return nil }
        var detector = ProstrationDetector(standing: pose, minGap: 3.0)
        var times: [TimeInterval] = []
        for r in readings where detector.feed(r.value, at: r.time) { times.append(r.time) }
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }.sorted()
        if !gaps.isEmpty {
            // Half the typical pace, so a quick one still counts but a double never does.
            detector.minGap = min(8, max(2, gaps[gaps.count / 2] / 2))
        }
        detector.reset()
        return Result(detector: detector, found: times.count)
    }
}
