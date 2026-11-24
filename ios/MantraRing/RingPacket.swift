import Foundation

/// One accelerometer reading from the ring, in raw units (about 512 = 1 g).
struct Vector3: Equatable {
    let x: Int
    let y: Int
    let z: Int

    func distance(to other: Vector3) -> Double {
        let dx = Double(x - other.x), dy = Double(y - other.y), dz = Double(z - other.z)
        return (dx * dx + dy * dy + dz * dz).squareRoot()
    }

    var magnitude: Double { distance(to: Vector3(x: 0, y: 0, z: 0)) }
}

/// The ring's 16-byte command format: byte 0 = command, bytes 1–14 = payload,
/// byte 15 = sum of bytes 0–14, masked to 8 bits.
enum RingPacket {
    static let length = 16

    static let battery: [UInt8] = [0x03]
    static let accelerometerReading: [UInt8] = [0xA1, 0x03]
    static let stopRawStream: [UInt8] = [0xA1, 0x02]
    static let cameraModeOff: [UInt8] = [0x02, 0x06]
    /// The ring's own counting mode (QRing calls it tasbih): every tap is counted on
    /// the ring and reported as `73 25`. Same bytes as QRing's "Daily Tasbih" switch.
    static let ringCounterOn: [UInt8] = [0x3B, 0x02, 0x02, 0x03, 0x01]
    static let ringCounterOff: [UInt8] = [0x3B, 0x02, 0x02, 0x00, 0x01]

    static let startRawStream: [UInt8] = [0xA1, 0x04]

    /// Sets the ring's clock (`01`, BCD fields, last byte = language 1 = English).
    static func setTime(_ date: Date, calendar: Calendar = .current) -> [UInt8] {
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let bcd = { (value: Int?) -> UInt8 in UInt8(((value ?? 0) / 10) << 4 | ((value ?? 0) % 10)) }
        return [0x01, bcd((p.year ?? 2000) % 100), bcd(p.month), bcd(p.day), bcd(p.hour), bcd(p.minute), bcd(p.second), 1]
    }

    static func make(_ bytes: [UInt8]) -> Data {
        var body = Array(bytes.prefix(length - 1))
        body += [UInt8](repeating: 0, count: length - 1 - body.count)
        return Data(body + [checksum(body)])
    }

    static func isValid(_ data: Data) -> Bool {
        let bytes = [UInt8](data)
        return bytes.count == length && checksum(Array(bytes.prefix(length - 1))) == bytes[length - 1]
    }

    /// Parses an `A1 03` reply. Values are 12-bit signed; the ring sends them in Y, Z, X order.
    static func accelerometer(from data: Data) -> Vector3? {
        let b = [UInt8](data)
        guard isValid(data), b[0] == 0xA1, b[1] == 0x03 else { return nil }
        return Vector3(x: int12(b[6], b[7]), y: int12(b[2], b[3]), z: int12(b[4], b[5]))
    }

    /// Parses the ring's tasbih report `73 25`: bytes 2–5 = running total, big-endian.
    static func tasbihTotal(from data: Data) -> Int? {
        let b = [UInt8](data)
        guard isValid(data), b[0] == 0x73, b[1] == 0x25 else { return nil }
        return b[2...5].reduce(0) { $0 << 8 | Int($1) }
    }

    /// Parses a `03` reply into a battery percentage.
    static func batteryLevel(from data: Data) -> Int? {
        let b = [UInt8](data)
        guard isValid(data), b[0] == 0x03 else { return nil }
        return Int(b[1])
    }

    private static func checksum(_ bytes: [UInt8]) -> UInt8 {
        UInt8(bytes.reduce(0) { ($0 + Int($1)) & 0xFF })
    }

    private static func int12(_ high: UInt8, _ low: UInt8) -> Int {
        let value = (Int(high) << 4) | (Int(low) & 0x0F)
        return value >= 2048 ? value - 4096 : value
    }
}
