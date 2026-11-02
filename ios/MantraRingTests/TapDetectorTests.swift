import XCTest
@testable import MantraRing

final class TapDetectorTests: XCTestCase {
    private let rest = Vector3(x: 0, y: 0, z: 512)
    private func jolt(_ size: Int) -> Vector3 { Vector3(x: size, y: 0, z: 512) }

    /// A detector that is already past its settle time.
    private func settled() -> TapDetector {
        var detector = TapDetector()
        _ = detector.feed(rest, at: 0)
        _ = detector.feed(Vector3(x: 1, y: 0, z: 512), at: 3)
        return detector
    }

    func testCountsJoltAboveThreshold() {
        var detector = settled()
        XCTAssertTrue(detector.feed(jolt(60), at: 4))
    }

    func testIgnoresJoltBelowThreshold() {
        var detector = settled()
        XCTAssertFalse(detector.feed(jolt(30), at: 4))
    }

    func testIgnoresJoltsWhileSettling() {
        var detector = TapDetector()
        _ = detector.feed(rest, at: 0)
        XCTAssertFalse(detector.feed(jolt(300), at: 1))
    }

    func testSecondSpikeWithinDeadTimeIsSameTap() {
        var detector = settled()
        XCTAssertTrue(detector.feed(jolt(100), at: 4.0))
        XCTAssertFalse(detector.feed(rest, at: 4.3))
        XCTAssertTrue(detector.feed(jolt(100), at: 5.0))
    }

    func testRepeatedReadingIsSkippedNotComparedToItself() {
        var detector = settled()
        XCTAssertTrue(detector.feed(jolt(100), at: 4.0))
        XCTAssertFalse(detector.feed(jolt(100), at: 4.9))
        // Next distinct reading is compared with the last distinct one.
        XCTAssertTrue(detector.feed(rest, at: 5.0))
    }

    func testThresholdIsAdjustable() {
        var detector = settled()
        detector.threshold = 100
        XCTAssertFalse(detector.feed(jolt(60), at: 4))
    }

    func testResetRestartsSettleTime() {
        var detector = settled()
        detector.reset()
        _ = detector.feed(rest, at: 10)
        XCTAssertFalse(detector.feed(jolt(300), at: 11))
    }
}
