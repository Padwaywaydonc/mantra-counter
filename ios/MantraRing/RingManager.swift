import CoreBluetooth
import Foundation

/// Connects to the Colmi ring and turns its accelerometer into tap events.
///
/// The ring has no tap event, so we ask for one reading (`A1 03`) at a time and
/// send the next request as soon as a reply arrives. Driving the loop from replies
/// (not a timer) keeps it running while the app is in the background.
final class RingManager: NSObject, ObservableObject {
    enum State: Equatable {
        case bluetoothOff, unauthorized, searching, connecting, connected
    }

    private enum UUIDs {
        static let service = CBUUID(string: "6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E")
        static let write = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
        static let notify = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    }

    private static let namePrefix = "R11C"
    private static let restoreID = "MantraRingCentral"
    private static let savedRingKey = "ringIdentifier"
    /// Requests kept in flight: more keeps the radio busy so the ring returns fresh
    /// readings more often (2 gave ~9 fresh/s on iPhone vs 12–15 on a PC), and one
    /// lost reply never stalls the loop.
    private static let requestsInFlight = 4
    private static let stallTimeout: TimeInterval = 1.0

    @Published private(set) var state: State = .searching
    @Published private(set) var ringName: String?
    @Published private(set) var battery: Int?
    /// Diagnostics: fresh accelerometer readings per second, and the latest judged movements.
    @Published private(set) var readingsPerSecond = 0
    @Published private(set) var recentMovements: [TapDetector.Movement] = []
    /// Raw recording for tuning: every reading as "seconds,x,y,z".
    @Published private(set) var isRecording = false
    @Published private(set) var recordingURL: URL?

    var threshold: Double {
        get { detector.threshold }
        set { detector.threshold = newValue }
    }

    private let onTap: () -> Void
    private var central: CBCentralManager!
    private var ring: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var detector = TapDetector()
    private var pendingWrites: [Data] = []
    private var lastReplyAt = Date.distantPast
    private var watchdog: Timer?
    private var lastReading: Vector3?
    private var freshReadings = 0
    private var rateWindowStart = Date()
    private var recordedLines: [String] = []
    private var recordingStart = Date()
    private var searchRetry: Timer?

    init(threshold: Double, onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init()
        detector.threshold = threshold
        central = CBCentralManager(delegate: self, queue: nil,
                                   options: [CBCentralManagerOptionRestoreIdentifierKey: Self.restoreID])
    }

    /// Records every reading for `seconds`, then offers the file in `recordingURL`.
    func record(seconds: TimeInterval = 30) {
        recordedLines = ["t,x,y,z"]
        recordingStart = Date()
        recordingURL = nil
        isRecording = true
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in self?.finishRecording() }
    }

    private func finishRecording() {
        isRecording = false
        let stamp = ISO8601DateFormatter().string(from: recordingStart).replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ring-\(stamp).csv")
        do {
            try recordedLines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            recordingURL = url
        } catch {
            recordingURL = nil
        }
        recordedLines = []
    }

    /// Drops the remembered ring and searches again.
    func forgetRing() {
        UserDefaults.standard.removeObject(forKey: Self.savedRingKey)
        if let ring { central.cancelPeripheralConnection(ring) }
        ring = nil
        startSearch()
    }

    // MARK: - Connecting

    private func startSearch() {
        guard central.state == .poweredOn else { return }
        if let saved = savedRing() ?? alreadyConnectedRing() {
            remember(saved)
            connect(saved)
            return
        }
        state = .searching
        // The ring advertises only its name, not its service UUID.
        central.scanForPeripherals(withServices: nil)
        searchRetry?.invalidate()
        searchRetry = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            guard let self, self.state == .searching, let ring = self.alreadyConnectedRing() else { return }
            self.remember(ring)
            self.connect(ring)
        }
    }

    /// A ring paired in iOS Settings (e.g. by QRing) stays connected to the phone
    /// and stops advertising, so scanning never finds it.
    private func alreadyConnectedRing() -> CBPeripheral? {
        central.retrieveConnectedPeripherals(withServices: [UUIDs.service])
            .first { ($0.name ?? "").hasPrefix(Self.namePrefix) }
    }

    private func remember(_ peripheral: CBPeripheral) {
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.savedRingKey)
    }

    private func savedRing() -> CBPeripheral? {
        guard let text = UserDefaults.standard.string(forKey: Self.savedRingKey),
              let id = UUID(uuidString: text) else { return nil }
        return central.retrievePeripherals(withIdentifiers: [id]).first
    }

    private func connect(_ peripheral: CBPeripheral) {
        central.stopScan()
        searchRetry?.invalidate()
        searchRetry = nil
        ring = peripheral
        ringName = peripheral.name
        peripheral.delegate = self
        state = .connecting
        // A pending connect never times out: the ring is picked up whenever it is back in range.
        central.connect(peripheral)
    }

    // MARK: - Polling

    private func startPolling() {
        detector.reset()
        send(RingPacket.stopRawStream)
        send(RingPacket.cameraModeOff)
        send(RingPacket.battery)
        for _ in 0..<Self.requestsInFlight { requestReading() }
        lastReplyAt = Date()
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.restartIfStalled()
        }
    }

    private func stopPolling() {
        watchdog?.invalidate()
        watchdog = nil
        pendingWrites.removeAll()
        writeChar = nil
    }

    private func restartIfStalled() {
        guard state == .connected, Date().timeIntervalSince(lastReplyAt) > Self.stallTimeout else { return }
        lastReplyAt = Date()
        for _ in 0..<Self.requestsInFlight { requestReading() }
    }

    private func requestReading() { send(RingPacket.accelerometerReading) }

    private func countRate(_ reading: Vector3) {
        if reading != lastReading { freshReadings += 1 }
        lastReading = reading
        let elapsed = Date().timeIntervalSince(rateWindowStart)
        guard elapsed >= 2 else { return }
        readingsPerSecond = Int((Double(freshReadings) / elapsed).rounded())
        freshReadings = 0
        rateWindowStart = Date()
    }

    private func send(_ command: [UInt8]) {
        pendingWrites.append(RingPacket.make(command))
        flushWrites()
    }

    private func flushWrites() {
        guard let ring, let writeChar else { return }
        while !pendingWrites.isEmpty && ring.canSendWriteWithoutResponse {
            ring.writeValue(pendingWrites.removeFirst(), for: writeChar, type: .withoutResponse)
        }
    }

    private func handle(_ data: Data) {
        if let reading = RingPacket.accelerometer(from: data) {
            lastReplyAt = Date()
            requestReading()
            countRate(reading)
            if isRecording {
                recordedLines.append(String(format: "%.3f,%d,%d,%d", Date().timeIntervalSince(recordingStart),
                                            reading.x, reading.y, reading.z))
            }
            if let movement = detector.feed(reading, at: ProcessInfo.processInfo.systemUptime) {
                recentMovements = Array(([movement] + recentMovements).prefix(10))
                if movement.verdict == .tap { onTap() }
            }
        } else if let level = RingPacket.batteryLevel(from: data) {
            battery = level
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension RingManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if let ring, ring.state == .connected {
                peripheral(ring, didDiscoverServices: nil)
            } else if let ring {
                connect(ring)
            } else {
                startSearch()
            }
        case .unauthorized:
            state = .unauthorized
        default:
            stopPolling()
            state = .bluetoothOff
        }
    }

    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        if let restored = (dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral])?.first {
            ring = restored
            ringName = restored.name
            restored.delegate = self
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? ""
        guard name.hasPrefix(Self.namePrefix) else { return }
        remember(peripheral)
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([UUIDs.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        stopPolling()
        guard ring?.identifier == peripheral.identifier else { return }
        connect(peripheral)
    }
}

// MARK: - CBPeripheralDelegate

extension RingManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == UUIDs.service }) else {
            peripheral.discoverServices([UUIDs.service])
            return
        }
        peripheral.discoverCharacteristics([UUIDs.write, UUIDs.notify], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        let chars = service.characteristics ?? []
        writeChar = chars.first { $0.uuid == UUIDs.write }
        if let notify = chars.first(where: { $0.uuid == UUIDs.notify }) {
            peripheral.setNotifyValue(true, for: notify)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == UUIDs.notify, characteristic.isNotifying, writeChar != nil else { return }
        state = .connected
        startPolling()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        handle(data)
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        flushWrites()
    }
}
