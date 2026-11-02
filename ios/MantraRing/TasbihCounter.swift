import Foundation

/// Turns the ring's own tasbih count reports into taps.
///
/// With tasbih switched on (in QRing), the ring counts every tap itself and sends
/// `73 25` with its running total. We add the difference to our count, so a lost
/// report is caught up by the next one, and a duplicate adds nothing.
struct TasbihCounter {
    /// Larger jumps mean the ring's total was changed elsewhere (e.g. reset in QRing).
    static let maxCatchUp = 20

    private var last: Int?

    mutating func reset() { last = nil }

    /// How many taps this report of the ring's total adds.
    mutating func taps(forRingTotal total: Int) -> Int {
        defer { last = total }
        guard let last else { return 1 }
        if total == last { return 0 }
        let difference = total - last
        return (1...Self.maxCatchUp).contains(difference) ? difference : 1
    }
}
