import XCTest
@testable import MantraRing

final class TasbihCounterTests: XCTestCase {
    func testFirstReportIsOneTap() {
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

    func testDuplicateReportAddsNothing() {
        var counter = TasbihCounter()
        _ = counter.taps(forRingTotal: 31)
        XCTAssertEqual(counter.taps(forRingTotal: 31), 0)
    }

    func testResetOnRingCountsOneTap() {
        var counter = TasbihCounter()
        _ = counter.taps(forRingTotal: 58)
        XCTAssertEqual(counter.taps(forRingTotal: 1), 1)
    }

    func testHugeJumpCountsOneTap() {
        var counter = TasbihCounter()
        _ = counter.taps(forRingTotal: 5)
        XCTAssertEqual(counter.taps(forRingTotal: 500), 1)
    }
}
