import XCTest
@testable import MantraRing

final class RingPacketTests: XCTestCase {
    private func data(_ hex: String) -> Data {
        Data(hex.split(separator: " ").map { UInt8($0, radix: 16)! })
    }

    func testBatteryRequestMatchesWhatTheRingAccepted() {
        XCTAssertEqual(RingPacket.make(RingPacket.battery),
                       data("03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 03"))
    }

    func testAccelerometerRequestChecksum() {
        XCTAssertEqual(RingPacket.make(RingPacket.accelerometerReading),
                       data("a1 03 00 00 00 00 00 00 00 00 00 00 00 00 00 a4"))
    }

    func testParsesBatteryReplyCapturedFromRing() {
        XCTAssertEqual(RingPacket.batteryLevel(from: data("03 64 00 00 00 00 00 00 00 00 00 00 00 00 00 67")), 100)
    }

    func testParsesAccelerometerReplyCapturedFromRing() {
        let reading = RingPacket.accelerometer(from: data("a1 03 fc c0 10 6c e3 dc 00 00 00 00 00 00 00 9b"))
        XCTAssertEqual(reading, Vector3(x: -452, y: -64, z: 268))
        // At rest the magnitude is about 1 g = 512 units.
        let magnitude = reading!.distance(to: Vector3(x: 0, y: 0, z: 0))
        XCTAssertEqual(magnitude, 512, accuracy: 30)
    }

    func testRejectsBadChecksum() {
        XCTAssertNil(RingPacket.accelerometer(from: data("a1 03 fc c0 10 6c e3 dc 00 00 00 00 00 00 00 00")))
    }

    func testRejectsUnsupportedCommandReply() {
        let error = data("9c ee 00 00 00 00 00 00 00 00 00 00 00 00 00 8a")
        XCTAssertNil(RingPacket.accelerometer(from: error))
        XCTAssertNil(RingPacket.batteryLevel(from: error))
    }

    func testParsesTasbihReportCapturedFromRing() {
        XCTAssertEqual(RingPacket.tasbihTotal(from: data("73 25 00 00 00 1f 00 1f 00 00 00 00 00 00 00 d6")), 31)
        XCTAssertEqual(RingPacket.tasbihTotal(from: data("73 25 00 00 00 3a 00 3a 00 00 00 00 00 00 00 0c")), 58)
    }

    func testTasbihReportIsNotAccelerometer() {
        XCTAssertNil(RingPacket.accelerometer(from: data("73 25 00 00 00 1f 00 1f 00 00 00 00 00 00 00 d6")))
    }

    func testRingCounterSwitchMatchesQRing() {
        XCTAssertEqual(RingPacket.make(RingPacket.ringCounterOn),
                       data("3b 02 02 03 01 00 00 00 00 00 00 00 00 00 00 43"))
        XCTAssertEqual(RingPacket.make(RingPacket.ringCounterOff),
                       data("3b 02 02 00 01 00 00 00 00 00 00 00 00 00 00 40"))
    }

    func testSetTimeUsesBCDFields() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 7, minute: 45, second: 9))!
        XCTAssertEqual(RingPacket.setTime(date, calendar: calendar), [0x01, 0x26, 0x11, 0x03, 0x07, 0x45, 0x09, 0x01])
    }
}
