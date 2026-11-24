import XCTest
@testable import MantraRing

final class TasbihCounterTests: XCTestCase {
    func testFirstReportEverIsOneTap() {
        var counter = TasbihCounter()
        XCTAssertEqual(counter.taps(forRingTotal: 31), 1)
    }

    func testEachIncrementIsOneTap() {
        var counter = TasbihCounter()
        let taps = (31...58).map { counter.taps(forRingTotal: $0) }
        XCTAssertEqual(taps.reduce(0, +), 28)
    }

    func testLostReportIsCaughtUp() {
        var counter = TasbihCounter()
        _ = counter.taps(forRingTotal: 31)
        XCTAssertEqual(counter.taps(forRingTotal: 34), 3)
    }

    func testTapsMadeWhileDisconnectedAreCaughtUpAfterRelaunch() {
        // The app saw 321 last time; the ring was tapped 30 more times offline, then once live.
        var counter = TasbihCounter(last: 321)
        XCTAssertEqual(counter.taps(forRingTotal: 352), 31)
    }

    func testDuplicateReportAddsNothing() {
        var counter = TasbihCounter(last: 31)
        XCTAssertEqual(counter.taps(forRingTotal: 31), 0)
    }

    func testResetRingCountsTapsSinceReset() {
        var counter = TasbihCounter(last: 207)
        XCTAssertEqual(counter.taps(forRingTotal: 5), 5)
    }

    func testImplausibleJumpCountsOneTap() {
        var counter = TasbihCounter(last: 5)
        XCTAssertEqual(counter.taps(forRingTotal: 5 + TasbihCounter.maxCatchUp + 1), 1)
    }
}
