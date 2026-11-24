import Foundation

/// Turns the ring's own count reports into taps.
///
/// With counting mode on, the ring counts every tap itself and sends `73 25` with its
/// running total — also while the app isn't connected. We add the difference to the
/// last total we saw, which is kept across launches, so taps made offline are caught up
/// with the first report after reconnecting. A duplicate adds nothing; a total lower
/// than before means the ring's count was reset, so the new total is what was tapped since.
struct TasbihCounter {
    /// Bigger jumps are treated as a reset or bad data rather than real taps.
    static let maxCatchUp = 10_000
    static let storageKey = "ringTotal"

    private(set) var last: Int?

    init(last: Int? = nil) {
        self.last = last
    }

    /// How many taps this report of the ring's total adds.
    mutating func taps(forRingTotal total: Int) -> Int {
        defer { last = total }
        guard let last else { return 1 }
        if total == last { return 0 }
        if total > last {
            let difference = total - last
            return difference <= Self.maxCatchUp ? difference : 1
        }
        return (1...Self.maxCatchUp).contains(total) ? total : 1
    }
}
