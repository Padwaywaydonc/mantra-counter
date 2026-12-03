import Foundation

/// Counts full prostrations from the ring's accelerometer.
///
/// The ring only feels which way gravity pulls on the hand. A prostration is counted when
/// the hand holds pose A and then, within a few seconds, pose B. For a Korean bow these are
/// palms down on the floor, then palms turned up: the hand turns over, which walking or
/// sitting never does. Both poses depend on how the ring sits on the finger and on the
/// person's style, so calibration learns them from a few prostrations.
///
/// Recording of 108 prostrations (5 Nov 2026): 102 counted with the calibrated poses
/// (the previous "leave and return to standing" rule found 81), 1 false count in the
/// hour after. None in the tap, waving and hold recordings.
struct ProstrationDetector {
    static let defaultA = Vector3(x: -115, y: -117, z: -492)   // palms down
    static let defaultB = Vector3(x: -53, y: -110, z: 525)     // palms up
    static let posesKey = "prostrationPoses"
    static let minGapKey = "prostrationMinGap"
    /// nearAngle, hold, within – learned from recent days (absent: the defaults below).
    static let timingKey = "prostrationTiming"

    var poseA: Vector3
    var poseB: Vector3
    /// Within this angle counts as holding a pose.
    var nearAngle = 35.0
    /// A pose has to be held this long.
    var hold: TimeInterval = 0.2
    /// B must follow A within this time.
    var within: TimeInterval = 6
    /// Never two counts closer than this.
    var minGap: TimeInterval = 3

    private var lastA: TimeInterval?
    private var aSince: TimeInterval?
    private var bSince: TimeInterval?
    private var lastCount = -TimeInterval.infinity

    init(poseA: Vector3 = ProstrationDetector.defaultA, poseB: Vector3 = ProstrationDetector.defaultB,
         minGap: TimeInterval = 3) {
        self.poseA = poseA
        self.poseB = poseB
        self.minGap = minGap
    }

    /// The calibrated detector (or the defaults).
    static func saved(_ defaults: UserDefaults = .standard) -> ProstrationDetector {
        var detector = ProstrationDetector()
        if let v = defaults.array(forKey: posesKey) as? [Int], v.count == 6 {
            detector.poseA = Vector3(x: v[0], y: v[1], z: v[2])
            detector.poseB = Vector3(x: v[3], y: v[4], z: v[5])
        }
        let gap = defaults.double(forKey: minGapKey)
        if gap > 0 { detector.minGap = gap }
        if let t = defaults.array(forKey: timingKey) as? [Double], t.count == 3 {
            (detector.nearAngle, detector.hold, detector.within) = (t[0], t[1], t[2])
        }
        return detector
    }

    func save(_ defaults: UserDefaults = .standard) {
        defaults.set([poseA.x, poseA.y, poseA.z, poseB.x, poseB.y, poseB.z], forKey: Self.posesKey)
        defaults.set(minGap, forKey: Self.minGapKey)
        defaults.set([nearAngle, hold, within], forKey: Self.timingKey)
    }

    mutating func reset() {
        lastA = nil
        aSince = nil
        bSince = nil
        lastCount = -.infinity
    }

    /// Returns true when this reading completes a prostration.
    mutating func feed(_ reading: Vector3, at time: TimeInterval) -> Bool {
        if reading.angle(to: poseA) < nearAngle {
            let since = aSince ?? time
            aSince = since
            if time - since >= hold { lastA = time }
        } else {
            aSince = nil
        }
        guard reading.angle(to: poseB) < nearAngle else {
            bSince = nil
            return false
        }
        let since = bSince ?? time
        bSince = since
        guard time - since >= hold, let a = lastA, time - a <= within, time - lastCount >= minGap else { return false }
        lastCount = time
        lastA = nil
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

/// Learns one person's prostrations from a recording of a few: which two held hand poses
/// follow each other once per prostration.
enum ProstrationCalibration {
    struct Reading {
        let time: TimeInterval
        let value: Vector3
    }

    struct Result {
        let detector: ProstrationDetector
        let found: Int
    }

    /// Picks the pose pair whose count matches what was done. Only poses held about once
    /// per prostration are candidates; among equal matches the most often held, most
    /// different pair wins (fitting a pair to few prostrations otherwise overfits).
    static func calibrate(_ readings: [Reading], expected: Int) -> Result? {
        let poses = stillPoses(readings).filter { $0.count >= max(2, expected - 1) }
        var best: (key: (Int, Int, Double), result: Result)?
        for a in poses {
            for b in poses where a.pose != b.pose && a.pose.angle(to: b.pose) >= 90 {
                var detector = ProstrationDetector(poseA: a.pose, poseB: b.pose)
                let found = readings.filter { detector.feed($0.value, at: $0.time) }.count
                let key = (abs(found - expected), -(a.count + b.count), -a.pose.angle(to: b.pose))
                if best == nil || key < best!.key {
                    detector.reset()
                    best = (key, Result(detector: detector, found: found))
                }
            }
        }
        return best?.result
    }

    /// Hand poses held still for at least 0.3 s, merged when within 25°, with how often held.
    static func stillPoses(_ readings: [Reading]) -> [(pose: Vector3, count: Int)] {
        var poses: [(pose: Vector3, count: Int)] = []
        var segment: [Reading] = []
        func close() {
            guard let first = segment.first, let last = segment.last, last.time - first.time >= 0.3 else { return }
            let n = segment.count
            let mean = Vector3(x: segment.map(\.value.x).reduce(0, +) / n, y: segment.map(\.value.y).reduce(0, +) / n,
                               z: segment.map(\.value.z).reduce(0, +) / n)
            if let i = poses.firstIndex(where: { $0.pose.angle(to: mean) < 25 }) {
                poses[i].count += 1
            } else {
                poses.append((mean, 1))
            }
        }
        for r in readings {
            if let start = segment.first, r.value.angle(to: start.value) >= 20 {
                close()
                segment = []
            }
            segment.append(r)
        }
        close()
        return poses
    }
}
