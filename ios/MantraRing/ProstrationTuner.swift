import Foundation

/// Learns prostration settings from several days of recordings and the counts the person
/// says were right: which two hand poses mark a prostration, how close a reading must be
/// to a pose, how long it is held, and the timing between poses.
///
/// Every candidate is scored by how far its count is from the real count, summed over all
/// days. Quiet parts of each recording count too, so settings that count too eagerly lose.
enum ProstrationTuner {
    struct Day {
        let label: String
        let readings: [ProstrationCalibration.Reading]
        let actual: Int
    }

    struct Result {
        let detector: ProstrationDetector
        /// Count per day with the learned settings, in the order of the days given.
        let found: [Int]
        let foundBefore: [Int]
        var error: Int { zip(found, actuals).map { abs($0 - $1) }.reduce(0, +) }
        var errorBefore: Int { zip(foundBefore, actuals).map { abs($0 - $1) }.reduce(0, +) }
        let actuals: [Int]
    }

    static let nearAngles: [Double] = [25, 30, 35, 40, 45]
    static let holds: [TimeInterval] = [0.1, 0.2, 0.3]
    static let withins: [TimeInterval] = [4, 6, 8, 10]
    static let minGaps: [TimeInterval] = [1.5, 2, 2.5, 3, 4]

    static func tune(_ days: [Day], current: ProstrationDetector) -> Result? {
        guard !days.isEmpty else { return nil }
        let times = days.map { $0.readings.map(\.time) }
        let actuals = days.map(\.actual)

        // Candidate poses: held often on these days, plus the current pair.
        var poses = candidatePoses(days)
        for pose in [current.poseA, current.poseB] where !poses.contains(where: { $0.angle(to: pose) < 25 }) {
            poses.append(pose)
        }
        // Angle of every reading to every candidate pose, computed once.
        let angles = poses.map { pose in days.map { $0.readings.map { $0.value.angle(to: pose) } } }

        func counts(_ a: Int, _ b: Int, _ p: Params) -> [Int] {
            days.indices.map { count(times[$0], angles[a][$0], angles[b][$0], p) }
        }
        func error(_ found: [Int]) -> Int { zip(found, actuals).map { abs($0 - $1) }.reduce(0, +) }

        // First the pose pair with the current timing, then the timing for the best pairs.
        let now = Params(current)
        var pairs: [(a: Int, b: Int, error: Int)] = []
        for a in poses.indices {
            for b in poses.indices where a != b && poses[a].angle(to: poses[b]) >= 60 {
                pairs.append((a, b, error(counts(a, b, now))))
            }
        }
        var best: (key: (Int, Double), a: Int, b: Int, p: Params, found: [Int])?
        for pair in pairs.sorted(by: { $0.error < $1.error }).prefix(3) {
            for near in nearAngles {
                for hold in holds {
                    for within in withins {
                        for gap in minGaps {
                            let p = Params(nearAngle: near, hold: hold, within: within, minGap: gap)
                            let found = counts(pair.a, pair.b, p)
                            let key = (error(found), p.distance(to: now))
                            if best == nil || key < best!.key { best = (key, pair.a, pair.b, p, found) }
                        }
                    }
                }
            }
        }
        guard let best else { return nil }
        var detector = ProstrationDetector(poseA: poses[best.a], poseB: poses[best.b], minGap: best.p.minGap)
        (detector.nearAngle, detector.hold, detector.within) = (best.p.nearAngle, best.p.hold, best.p.within)
        let before = days.map { day -> Int in
            var d = current
            d.reset()
            return day.readings.filter { d.feed($0.value, at: $0.time) }.count
        }
        return Result(detector: detector, found: best.found, foundBefore: before, actuals: actuals)
    }

    struct Params {
        var nearAngle: Double
        var hold: TimeInterval
        var within: TimeInterval
        var minGap: TimeInterval

        init(nearAngle: Double, hold: TimeInterval, within: TimeInterval, minGap: TimeInterval) {
            (self.nearAngle, self.hold, self.within, self.minGap) = (nearAngle, hold, within, minGap)
        }

        init(_ d: ProstrationDetector) {
            self.init(nearAngle: d.nearAngle, hold: d.hold, within: d.within, minGap: d.minGap)
        }

        /// Prefer settings close to the current ones when several fit equally well.
        func distance(to other: Params) -> Double {
            abs(nearAngle - other.nearAngle) / 5 + abs(hold - other.hold) / 0.1
                + abs(within - other.within) / 2 + abs(minGap - other.minGap) / 0.5
        }
    }

    /// Same rule as `ProstrationDetector.feed`, on precomputed angles (fast enough to try
    /// thousands of settings on a week of readings).
    static func count(_ times: [TimeInterval], _ toA: [Double], _ toB: [Double], _ p: Params) -> Int {
        var lastA: TimeInterval?
        var aSince: TimeInterval?
        var bSince: TimeInterval?
        var lastCount = -TimeInterval.infinity
        var n = 0
        for i in times.indices {
            let t = times[i]
            if toA[i] < p.nearAngle {
                let since = aSince ?? t
                aSince = since
                if t - since >= p.hold { lastA = t }
            } else {
                aSince = nil
            }
            guard toB[i] < p.nearAngle else {
                bSince = nil
                continue
            }
            let since = bSince ?? t
            bSince = since
            guard t - since >= p.hold, let a = lastA, t - a <= p.within, t - lastCount >= p.minGap else { continue }
            lastCount = t
            lastA = nil
            n += 1
        }
        return n
    }

    /// Poses held at least three times on some day, merged across days, most held first.
    static func candidatePoses(_ days: [Day], limit: Int = 8) -> [Vector3] {
        var merged: [(pose: Vector3, count: Int)] = []
        for day in days {
            for held in ProstrationCalibration.stillPoses(day.readings) where held.count >= 3 {
                if let i = merged.firstIndex(where: { $0.pose.angle(to: held.pose) < 25 }) {
                    merged[i].count += held.count
                } else {
                    merged.append(held)
                }
            }
        }
        return merged.sorted { $0.count > $1.count }.prefix(limit).map(\.pose)
    }
}
