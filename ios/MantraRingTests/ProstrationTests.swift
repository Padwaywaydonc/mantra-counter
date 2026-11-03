import XCTest
@testable import MantraRing

final class ProstrationTests: XCTestCase {
    private func replay(_ name: String, every step: TimeInterval = 0) throws -> Int {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "csv"))
        var detector = ProstrationDetector()
        var count = 0
        var next = 0.0
        for line in try String(contentsOf: url, encoding: .utf8).split(whereSeparator: \.isNewline).dropFirst() {
            let f = line.split(separator: ",").compactMap { Double($0) }
            guard f.count == 4, f[0] >= next else { continue }
            next = f[0] + step
            if detector.feed(Vector3(x: Int(f[1]), y: Int(f[2]), z: Int(f[3])), at: f[0]) { count += 1 }
        }
        return count
    }

    // MARK: - Real recordings (3 Nov 2026)

    func testEightFullProstrationsAreMostlyFound() throws {
        let count = try replay("prostrations-8")
        XCTAssertTrue((5...8).contains(count), "found \(count) of 8")
    }

    func testThreeReadingsPerSecondAreEnough() throws {
        let count = try replay("prostrations-8", every: 1.0 / 3)
        XCTAssertTrue((5...8).contains(count), "found \(count) of 8")
    }

    func testDeskRecordingsCountNoProstrations() throws {
        for name in ["taps-15", "taps-20", "iphone-15-taps", "hold-3s"] {
            XCTAssertEqual(try replay(name), 0, name)
        }
    }

    func testWavingCountsAtMostOne() throws {
        XCTAssertLessThanOrEqual(try replay("wave-only"), 1)
    }

    // MARK: - Sequence

    private let upright = ProstrationDetector.uprightPose
    private let lying = ProstrationDetector.lyingPose

    private func run(_ poses: [Vector3], from start: TimeInterval = 0) -> Int {
        var detector = ProstrationDetector()
        var count = 0
        for (i, pose) in poses.enumerated() where detector.feed(pose, at: start + Double(i) * 0.3) {
            count += 1
        }
        return count
    }

    func testUprightThenLyingCountsOnce() {
        XCTAssertEqual(run(Array(repeating: upright, count: 3) + Array(repeating: lying, count: 6)), 1)
    }

    func testLyingWithoutStandingFirstDoesNotCount() {
        XCTAssertEqual(run(Array(repeating: lying, count: 10)), 0)
    }

    func testTwoProstrationsNeedStandingInBetween() {
        let one = Array(repeating: upright, count: 3) + Array(repeating: lying, count: 4)
        XCTAssertEqual(run(one + one), 2)
        XCTAssertEqual(run(one + Array(repeating: lying, count: 6)), 1)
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
