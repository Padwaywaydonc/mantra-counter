import XCTest
@testable import MantraRing

final class TapDetectorTests: XCTestCase {
    private let rest = Vector3(x: 0, y: 0, z: 512)
    private func jolt(_ size: Int) -> Vector3 { Vector3(x: size, y: 0, z: 512) }

    /// Feeds readings 70 ms apart (about the ring's rate) and returns how many taps came out.
    private func taps(_ readings: [Vector3], detector: inout TapDetector, from start: TimeInterval = 3) -> Int {
        var count = 0
        for (i, reading) in readings.enumerated() where detector.feed(reading, at: start + Double(i) * 0.07)?.verdict == .tap {
            count += 1
        }
        return count
    }

    /// A detector past its settle time, holding a resting reading.
    private func settled() -> TapDetector {
        var detector = TapDetector()
        _ = detector.feed(rest, at: 0)
        _ = detector.feed(Vector3(x: 1, y: 0, z: 512), at: 2.9)
        return detector
    }

    private let still: [Vector3] = (0..<10).map { Vector3(x: $0 % 2, y: 0, z: 512) }

    func testShortJoltIsTap() {
        var detector = settled()
        XCTAssertEqual(taps([jolt(100), rest] + still, detector: &detector), 1)
    }

    func testTapIsReportedOnlyAfterMovementEnds() {
        var detector = settled()
        XCTAssertNil(detector.feed(jolt(100), at: 3.0))
        XCTAssertNil(detector.feed(rest, at: 3.1))
        XCTAssertEqual(detector.feed(rest, at: 3.6)?.verdict, .tap)
    }

    func testSmallJoltIsIgnored() {
        var detector = settled()
        XCTAssertEqual(taps([jolt(30), rest] + still, detector: &detector), 0)
    }

    func testLongMovementIsNotTap() {
        var detector = settled()
        let wave = (0..<12).map { jolt($0 % 2 == 0 ? 100 : -100) }
        XCTAssertEqual(taps(wave + still, detector: &detector), 0)
    }

    func testStrongAccelerationIsNotTap() {
        var detector = settled()
        let swing = Vector3(x: 0, y: 0, z: 1_400)
        XCTAssertEqual(taps([swing, rest] + still, detector: &detector), 0)
    }

    func testIgnoresMovementWhileSettling() {
        var detector = TapDetector()
        XCTAssertEqual(taps([rest, jolt(100), rest] + still, detector: &detector, from: 0), 0)
    }

    func testTwoTapsCloserThanDeadTimeCountOnce() {
        var detector = settled()
        let doubleTap = [jolt(100), rest] + Array(still.prefix(6)) + [jolt(100), rest] + still
        XCTAssertEqual(taps(doubleTap, detector: &detector), 1)
    }

    func testVerdictExplainsRejection() {
        var detector = settled()
        _ = detector.feed(Vector3(x: 0, y: 0, z: 1_400), at: 3.0)
        _ = detector.feed(rest, at: 3.1)
        XCTAssertEqual(detector.feed(rest, at: 3.6)?.verdict, .tooStrong)
    }

    func testSensitiveThresholdDoesNotStretchTapWithTremor() {
        var detector = settled()
        detector.threshold = 25
        // Tremor of ~30 after the tap must not keep the movement going.
        let tremor = (0..<10).map { Vector3(x: $0 % 2 == 0 ? 30 : 0, y: 0, z: 512) }
        XCTAssertEqual(taps([jolt(100), rest] + tremor + still, detector: &detector), 1)
    }

    func testThresholdIsAdjustable() {
        var detector = settled()
        detector.threshold = 150
        XCTAssertEqual(taps([jolt(100), rest] + still, detector: &detector), 0)
    }

    // MARK: - Real recordings from the ring (2 Nov 2026)

    private func replay(_ name: String) throws -> Int {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "csv"))
        var detector = TapDetector()
        var count = 0
        for line in try String(contentsOf: url, encoding: .utf8).split(whereSeparator: \.isNewline).dropFirst() {
            let f = line.split(separator: ",").compactMap { Double($0) }
            guard f.count == 4 else { continue }
            if detector.feed(Vector3(x: Int(f[1]), y: Int(f[2]), z: Int(f[3])), at: f[0])?.verdict == .tap { count += 1 }
        }
        return count
    }

    func testRecordingOf15TapsCountsAlmostAll() throws {
        XCTAssertEqual(try replay("taps-15"), 15, accuracy: 1)
    }

    func testRecordingOf20TapsCountsAlmostAll() throws {
        XCTAssertEqual(try replay("taps-20"), 20, accuracy: 2)
    }

    func testRecordingOfWavingCountsAtMostOne() throws {
        XCTAssertLessThanOrEqual(try replay("wave-only"), 1)
    }
}
