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

    // MARK: - Real recordings

    /// 108 Korean prostrations on 5 Nov 2026 (palms down, then palms up on the floor).
    func testDefaultPosesCountTheMorningSession() throws {
        XCTAssertTrue((95...110).contains(count(try readings("prostrations-108"))))
    }

    func testThreeReadingsPerSecondAreEnough() throws {
        XCTAssertTrue((95...110).contains(count(try readings("prostrations-108", every: 1.0 / 3))))
    }

    func testDeskRecordingsCountNoProstrations() throws {
        for name in ["taps-15", "taps-20", "iphone-15-taps", "hold-3s", "wave-only"] {
            XCTAssertEqual(count(try readings(name)), 0, name)
        }
    }

    func testCalibrationOnFirstFiveCountsTheWholeSession() throws {
        let all = try readings("prostrations-108")
        let firstFive = all.filter { $0.time <= 63 }   // the first five end about a minute in
        let result = try XCTUnwrap(ProstrationCalibration.calibrate(firstFive, expected: 5))
        let total = count(all, detector: result.detector)
        let poses = "\(result.detector.poseA) -> \(result.detector.poseB)"
        XCTAssertEqual(result.found, 5, poses)
        XCTAssertTrue((95...110).contains(total), "whole session \(total), poses \(poses)")
    }

    func testCalibrationLearnsADifferentStyle() throws {
        // 3 Nov: a different style and ring position; the palms never turn up.
        let all = try readings("prostrations-8")
        // The first five of this recording end about 45 s in (the person did eight).
        let result = try XCTUnwrap(ProstrationCalibration.calibrate(all.filter { $0.time <= 45 }, expected: 5))
        let total = count(all, detector: result.detector)
        XCTAssertTrue((7...9).contains(total),
                      "found \(result.found) in window, \(total) overall, \(result.detector.poseA) -> \(result.detector.poseB)")
    }

    // MARK: - Sequence

    private let a = ProstrationDetector.defaultA
    private let b = ProstrationDetector.defaultB
    private let between = Vector3(x: -511, y: 97, z: -61)

    private func run(_ poses: [Vector3]) -> Int {
        var detector = ProstrationDetector()
        return poses.enumerated().filter { detector.feed($0.element, at: Double($0.offset) * 0.3) }.count
    }

    private func repeated(_ pose: Vector3, seconds: Double) -> [Vector3] {
        Array(repeating: pose, count: Int(seconds / 0.3))
    }

    func testPalmsDownThenUpCountsOnce() {
        XCTAssertEqual(run(repeated(between, seconds: 2) + repeated(a, seconds: 1) + repeated(b, seconds: 1)), 1)
    }

    func testPalmsUpWithoutDownFirstDoesNotCount() {
        XCTAssertEqual(run(repeated(between, seconds: 2) + repeated(b, seconds: 3)), 0)
    }

    func testTooSlowDoesNotCount() {
        XCTAssertEqual(run(repeated(a, seconds: 1) + repeated(between, seconds: 8) + repeated(b, seconds: 1)), 0)
    }

    func testCalibrationIsSavedAndLoaded() {
        let defaults = UserDefaults(suiteName: "ProstrationTests-calibration")!
        defaults.removePersistentDomain(forName: "ProstrationTests-calibration")
        ProstrationDetector(poseA: Vector3(x: 1, y: 2, z: 3), poseB: Vector3(x: 4, y: 5, z: 6), minGap: 4.5).save(defaults)
        let loaded = ProstrationDetector.saved(defaults)
        XCTAssertEqual(loaded.poseA, Vector3(x: 1, y: 2, z: 3))
        XCTAssertEqual(loaded.poseB, Vector3(x: 4, y: 5, z: 6))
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
