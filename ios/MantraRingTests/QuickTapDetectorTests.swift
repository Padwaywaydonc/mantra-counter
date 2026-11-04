import XCTest
@testable import MantraRing

final class QuickTapDetectorTests: XCTestCase {
    private func run(_ gesture: QuickTapDetector.Gesture, _ times: [TimeInterval]) -> [Bool] {
        var detector = QuickTapDetector(gesture: gesture)
        return times.map { detector.tap(at: $0) }
    }

    func testDoubleTapTriggers() {
        XCTAssertEqual(run(.double, [10.0, 10.3]), [false, true])
    }

    func testTripleTapCapturedOnRing() {
        // Captured on the ring: 38.28, 38.70, 38.93 s.
        XCTAssertEqual(run(.triple, [38.28, 38.70, 38.93]), [false, false, true])
    }

    func testMantraPaceNeverTriggers() {
        // Captured on the ring: about one tap per second.
        let pace: [TimeInterval] = [14.08, 15.21, 16.28, 17.41, 18.35]
        XCTAssertFalse(run(.double, pace).contains(true))
        XCTAssertFalse(run(.triple, pace).contains(true))
    }

    func testFastMantrasJustOverTheGapDoNotTrigger() {
        XCTAssertFalse(run(.double, [0, 0.5, 1.0, 1.5]).contains(true))
    }

    func testOldWideWindowCaseNoLongerTriggers() {
        // Three taps within 1.2 s but with a 0.7 s gap: the old detector fired here.
        XCTAssertFalse(run(.triple, [0, 0.7, 1.1]).contains(true))
    }

    func testOffNeverTriggers() {
        XCTAssertFalse(run(.off, [0, 0.1, 0.2, 0.3]).contains(true))
    }

    func testGestureStartsFresh() {
        XCTAssertEqual(run(.double, [0, 0.2, 0.4, 0.6]).filter { $0 }.count, 2)
    }
}
