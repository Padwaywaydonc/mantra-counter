import Foundation

/// Turns a stream of accelerometer readings into taps.
///
/// The ring reports no tap events, so we look at movement: a run of sudden jumps
/// between consecutive distinct readings is one *movement*. When the ring has
/// been still again for `quietTime`, the movement is judged:
///
/// - tap: short (0.1–0.4 s), total acceleration stays near 1 g (≤ 560 units)
/// - wave / hand movement: longer (1–1.5 s) and swings to 3–4 g (1,300–2,100)
///
/// Values measured on a Colmi R11C (about 12–15 fresh readings per second,
/// 1 g ≈ 512 units). A tap is reported once its movement has ended, about 0.4 s late.
struct TapDetector {
    static let defaultThreshold = 45.0

    /// Jump between readings that starts or extends a movement.
    var threshold = TapDetector.defaultThreshold
    /// Minimum time between two taps.
    var deadTime: TimeInterval = 0.8
    /// Readings right after connecting are the hand settling, not taps.
    var settleTime: TimeInterval = 2.5
    /// Stillness that ends a movement.
    var quietTime: TimeInterval = 0.4
    /// Longer movements are waves or hand movement.
    var maxTapDuration: TimeInterval = 0.5
    /// Taps keep total acceleration near 1 g; waves swing far above it.
    var maxTapAcceleration = 800.0
    var maxTapJump = 450.0

    private struct Movement {
        let start: TimeInterval
        var end: TimeInterval
        var peakJump: Double
        var peakAcceleration: Double
    }

    private var previous: Vector3?
    private var startedAt: TimeInterval?
    private var lastTapAt = -TimeInterval.infinity
    private var movement: Movement?

    mutating func reset() {
        previous = nil
        startedAt = nil
        lastTapAt = -.infinity
        movement = nil
    }

    /// Returns true when this reading completes a tap.
    mutating func feed(_ reading: Vector3, at time: TimeInterval) -> Bool {
        let start = startedAt ?? time
        startedAt = start

        var tapped = false
        if let finished = movement, time - finished.end > quietTime {
            movement = nil
            tapped = isTap(finished)
        }

        guard let last = previous else {
            previous = reading
            return tapped
        }
        // The sensor updates slower than we poll; repeats carry no information.
        guard reading != last else { return tapped }
        previous = reading
        guard time - start >= settleTime else { return tapped }

        let jump = reading.distance(to: last)
        if jump > threshold, movement == nil {
            movement = Movement(start: time, end: time, peakJump: 0, peakAcceleration: 0)
        }
        guard var current = movement else { return tapped }
        if jump > threshold {
            current.end = time
            current.peakJump = max(current.peakJump, jump)
        }
        current.peakAcceleration = max(current.peakAcceleration, reading.magnitude)
        movement = current
        return tapped
    }

    private mutating func isTap(_ movement: Movement) -> Bool {
        guard movement.end - movement.start <= maxTapDuration,
              movement.peakAcceleration <= maxTapAcceleration,
              movement.peakJump <= maxTapJump,
              movement.start - lastTapAt > deadTime
        else { return false }
        lastTapAt = movement.start
        return true
    }
}
