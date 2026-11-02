import Foundation

/// Turns a stream of accelerometer readings into taps.
///
/// The ring reports no tap events, so a tap is a sudden jump between two
/// consecutive *distinct* readings. Values tuned on a Colmi R11C at about
/// 12–15 fresh readings per second: noise at rest is about 11, thumb taps 46–534.
struct TapDetector {
    static let defaultThreshold = 45.0

    var threshold = TapDetector.defaultThreshold
    /// Further spikes within this time belong to the same tap.
    var deadTime: TimeInterval = 0.8
    /// Readings right after connecting are the hand settling, not taps.
    var settleTime: TimeInterval = 2.5

    private var previous: Vector3?
    private var startedAt: TimeInterval?
    private var lastTapAt = -TimeInterval.infinity

    mutating func reset() {
        previous = nil
        startedAt = nil
        lastTapAt = -.infinity
    }

    /// Returns true when this reading completes a tap.
    mutating func feed(_ reading: Vector3, at time: TimeInterval) -> Bool {
        let start = startedAt ?? time
        startedAt = start

        guard let last = previous else {
            previous = reading
            return false
        }
        // The sensor updates slower than we poll; repeats carry no information.
        guard reading != last else { return false }
        previous = reading

        guard time - start >= settleTime,
              reading.distance(to: last) > threshold,
              time - lastTapAt > deadTime
        else { return false }

        lastTapAt = time
        return true
    }
}
