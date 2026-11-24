import XCTest
@testable import MantraRing

final class MeditationTests: XCTestCase {
    private var clock = Date(timeIntervalSince1970: 0)

    private func makeTimer() -> MeditationTimer {
        MeditationTimer(now: { [unowned self] in clock }, notifies: false)
    }

    func testCountsDownFromChosenMinutes() {
        let timer = makeTimer()
        timer.start(minutes: 10)
        XCTAssertEqual(timer.remaining(), 600)
        clock += 150
        XCTAssertEqual(timer.remaining(), 450)
        XCTAssertEqual(timer.progress(), 0.25, accuracy: 0.001)
    }

    func testFinishesAndNeverGoesNegative() {
        let timer = makeTimer()
        timer.start(minutes: 5)
        clock += 400
        XCTAssertEqual(timer.remaining(), 0)
        XCTAssertTrue(timer.isFinished)
    }

    func testStopEndsTimer() {
        let timer = makeTimer()
        timer.start(minutes: 5)
        timer.stop()
        XCTAssertFalse(timer.isRunning)
    }

    func testElapsedMinutes() {
        let timer = makeTimer()
        timer.start(minutes: 25)
        clock += 7 * 60 + 50
        XCTAssertEqual(timer.elapsedMinutes(), 7)
        clock += 3600
        XCTAssertEqual(timer.elapsedMinutes(), 25)
    }

    func testChoicesIncludeTwentyFive() {
        XCTAssertEqual(MeditationTimer.choices, [5, 10, 15, 20, 25, 30])
    }

    func testFormat() {
        XCTAssertEqual(MeditationTimer.format(600), "10:00")
        XCTAssertEqual(MeditationTimer.format(59.2), "1:00")
        XCTAssertEqual(MeditationTimer.format(0), "0:00")
    }

    func testMalaRounds() {
        XCTAssertEqual(Mala.filled(for: 0), 0)
        XCTAssertEqual(Mala.filled(for: 107), 107)
        XCTAssertEqual(Mala.filled(for: 108), 0)
        XCTAssertEqual(Mala.rounds(for: 216), 2)
        XCTAssertEqual(Mala.filled(for: 230), 14)
    }
}
