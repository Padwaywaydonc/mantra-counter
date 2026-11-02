import XCTest
@testable import MantraRing

final class TripleTapDetectorTests: XCTestCase {
    private func run(_ times: [TimeInterval]) -> [Bool] {
        var detector = TripleTapDetector()
        return times.map { detector.tap(at: $0) }
    }

    func testThreeQuickTapsTrigger() {
        // Captured on the ring: 38.28, 38.70, 38.93 s.
        XCTAssertEqual(run([38.28, 38.70, 38.93]), [false, false, true])
    }

    func testMantraPaceNeverTriggers() {
        // Captured on the ring: 14.08 … 18.35 s, about 1 s apart.
        XCTAssertFalse(run([14.08, 15.21, 16.28, 17.41, 18.35]).contains(true))
    }

    func testTwoQuickTapsDoNotTrigger() {
        XCTAssertFalse(run([47.16, 47.34, 51.12]).contains(true))
    }

    func testTripleTapStartsFresh() {
        // Six quick taps are two triple taps, not four.
        XCTAssertEqual(run([0, 0.2, 0.4, 0.6, 0.8, 1.0]).filter { $0 }.count, 2)
    }

    func testSlightlySlowerTripleTapStillTriggers() {
        XCTAssertEqual(run([10.0, 10.5, 11.1]), [false, false, true])
    }
}
