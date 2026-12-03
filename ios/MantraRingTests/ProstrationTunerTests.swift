import XCTest
@testable import MantraRing

final class ProstrationTunerTests: XCTestCase {
    private func readings(_ name: String) throws -> [ProstrationCalibration.Reading] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "csv"))
        return ProstrationRecordings.parse(url).readings
    }

    /// The fast search must count exactly like the detector the app runs.
    func testFastCountMatchesTheDetector() throws {
        let all = try readings("prostrations-108")
        var detector = ProstrationDetector()
        let expected = all.filter { detector.feed($0.value, at: $0.time) }.count
        let fast = ProstrationTuner.count(all.map(\.time), all.map { $0.value.angle(to: detector.poseA) },
                                          all.map { $0.value.angle(to: detector.poseB) },
                                          .init(detector))
        XCTAssertEqual(fast, expected)
    }

    /// Two styles (5 Nov palms up, 3 Nov palms never up) and five desk recordings: one
    /// setting should fit all of them better than the defaults.
    func testLearnsFromSeveralDays() throws {
        var days = [ProstrationTuner.Day(label: "108", readings: try readings("prostrations-108"), actual: 108),
                    ProstrationTuner.Day(label: "8", readings: try readings("prostrations-8"), actual: 8)]
        for name in ["taps-15", "taps-20", "iphone-15-taps", "hold-3s", "wave-only"] {
            days.append(.init(label: name, readings: try readings(name), actual: 0))
        }
        let result = try XCTUnwrap(ProstrationTuner.tune(days, current: ProstrationDetector()))
        XCTAssertLessThan(result.error, result.errorBefore, "found \(result.found), before \(result.foundBefore)")
        XCTAssertLessThanOrEqual(result.error, 3, "found \(result.found)")
        XCTAssertEqual(Array(result.found.dropFirst(2)), [0, 0, 0, 0, 0], "no counts at the desk")

        // The learned settings, saved and loaded, count the same as in the search.
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "tuner-test"))
        defaults.removePersistentDomain(forName: "tuner-test")
        result.detector.save(defaults)
        var loaded = ProstrationDetector.saved(defaults)
        XCTAssertEqual(days[0].readings.filter { loaded.feed($0.value, at: $0.time) }.count, result.found[0])
    }

    func testRecordingFilesAreParsedWithTheCountedColumn() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("prostrations-test.csv")
        try "t,x,y,z,counted\n1.0,1,2,3,0\n1.1,4,5,6,1\n1.2,7,8\n".write(to: url, atomically: true, encoding: .utf8)
        let parsed = ProstrationRecordings.parse(url)
        XCTAssertEqual(parsed.readings.count, 2)
        XCTAssertEqual(parsed.counted, 1)
    }
}
