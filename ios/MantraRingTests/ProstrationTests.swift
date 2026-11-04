import XCTest
@testable import MantraRing

final class ProstrationTests: XCTestCase {
    private func readings(_ name: String, every step: TimeInterval = 0, from: TimeInterval = 0) throws
        -> [ProstrationCalibration.Reading] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "csv"))
        var out: [ProstrationCalibration.Reading] = []
        var next = from
        for line in try String(contentsOf: url, encoding: .utf8).split(whereSeparator: \.isNewline).dropFirst() {
            let f = line.split(separator: ",").compactMap { Double($0) }
            guard f.count == 4, f[0] >= next else { continue }
            next = f[0] + step
            out.append(.init(time: f[0], value: Vector3(x: Int(f[1]), y: Int(f[2]), z: Int(f[3]))))
        }
        return out
    }

    private func count(_ readings: [ProstrationCalibration.Reading],
                       detector: ProstrationDetector = ProstrationDetector()) -> Int {
        var detector = detector
        return readings.filter { detector.feed($0.value, at: $0.time) }.count
    }

    // MARK: - Real recordings (3 Nov 2026)

    func testEightFullProstrationsAreCounted() throws {
        XCTAssertTrue((7...8).contains(count(try readings("prostrations-8"))))
    }

    func testThreeReadingsPerSecondAreEnough() throws {
        XCTAssertTrue((6...8).contains(count(try readings("prostrations-8", every: 1.0 / 3))))
    }

    func testDeskRecordingsCountNoProstrations() throws {
        for name in ["taps-15", "taps-20", "iphone-15-taps", "hold-3s", "wave-only"] {
            XCTAssertEqual(count(try readings(name)), 0, name)
        }
    }

    func testCalibrationLearnsStandingPoseFromRecording() throws {
        // On the recording the person stands still from 1.5 s to 4 s.
        let result = try XCTUnwrap(ProstrationCalibration.calibrate(try readings("prostrations-8", from: 1.5),
                                                                    standingUntil: 2.5))
        XCTAssertTrue((7...8).contains(result.found), "found \(result.found)")
        XCTAssertLessThan(result.detector.standing.angle(to: ProstrationDetector.defaultStanding), 20)
        XCTAssertTrue((2...8).contains(result.detector.minGap))
    }

    // MARK: - Sequence

    private let standing = ProstrationDetector.defaultStanding
    // Hands on the floor, a pose from the recording (about 74° from standing).
    private let floor = Vector3(x: -281, y: -160, z: 425)

    private func run(_ poses: [Vector3]) -> Int {
        var detector = ProstrationDetector()
        return poses.enumerated().filter { detector.feed($0.element, at: Double($0.offset) * 0.3) }.count
    }

    private func repeated(_ pose: Vector3, seconds: Double) -> [Vector3] {
        Array(repeating: pose, count: Int(seconds / 0.3))
    }

    func testLeavingStandingAndComingBackCountsOnce() {
        XCTAssertEqual(run(repeated(standing, seconds: 2) + repeated(floor, seconds: 4) + repeated(standing, seconds: 2)), 1)
    }

    func testShortDipDoesNotCount() {
        XCTAssertEqual(run(repeated(standing, seconds: 2) + repeated(floor, seconds: 1) + repeated(standing, seconds: 2)), 0)
    }

    func testStayingDownDoesNotCount() {
        XCTAssertEqual(run(repeated(standing, seconds: 2) + repeated(floor, seconds: 20)), 0)
    }

    func testCalibrationIsSavedAndLoaded() {
        let defaults = UserDefaults(suiteName: "ProstrationTests-calibration")!
        defaults.removePersistentDomain(forName: "ProstrationTests-calibration")
        ProstrationDetector(standing: Vector3(x: 1, y: 2, z: 3), minGap: 4.5).save(defaults)
        let loaded = ProstrationDetector.saved(defaults)
        XCTAssertEqual(loaded.standing, Vector3(x: 1, y: 2, z: 3))
        XCTAssertEqual(loaded.minGap, 4.5)
    }

    // MARK: - Schedule

    private func time(_ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: hour, minute: minute))!
    }

    func testDailyWindow() {
        let schedule = ProstrationSchedule(mode: .window, start: 7 * 60 + 30, end: 8 * 60 + 30)
        XCTAssertFalse(schedule.isActive(at: time(7, 29)))
        XCTAssertTrue(schedule.isActive(at: time(7, 30)))
        XCTAssertTrue(schedule.isActive(at: time(8, 29)))
        XCTAssertFalse(schedule.isActive(at: time(8, 30)))
    }

    func testWindowOverMidnight() {
        let schedule = ProstrationSchedule(mode: .window, start: 23 * 60, end: 60)
        XCTAssertTrue(schedule.isActive(at: time(23, 30)))
        XCTAssertTrue(schedule.isActive(at: time(0, 30)))
        XCTAssertFalse(schedule.isActive(at: time(12, 0)))
    }

    func testOffAndAlways() {
        XCTAssertFalse(ProstrationSchedule(mode: .off, start: 0, end: 1440).isActive(at: time(8, 0)))
        XCTAssertTrue(ProstrationSchedule(mode: .always, start: 0, end: 0).isActive(at: time(3, 0)))
    }

    func testDefaultsAreHalfPastSevenToHalfPastEight() {
        let schedule = ProstrationSchedule.load(UserDefaults(suiteName: "ProstrationTests-empty")!)
        XCTAssertEqual(schedule, ProstrationSchedule(mode: .window, start: 450, end: 510))
    }
}
