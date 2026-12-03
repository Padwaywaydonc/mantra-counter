import CoreBluetooth
import Foundation

/// Connects to the Colmi ring and turns it into tap events, from one of two sources:
///
/// - `.ring` (default): the ring's built-in counter (QRing calls it tasbih). We switch
///   it on when connecting; the ring then reports its running total (`73 25`) on
///   every tap — exact.
/// - `.motion`: fallback without tasbih. We ask for one accelerometer reading (`A1 03`)
///   at a time and detect taps from motion (~9 of 10). The next request is sent as
///   soon as a reply arrives, which keeps the loop running in the background.
final class RingManager: NSObject, ObservableObject {
    enum Source: String, CaseIterable {
        case ring, motion
    }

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
    /// Requests kept in flight, so one lost reply never stalls the loop. Measured on
    /// iPhone: 2 gave ~9 fresh readings/s, 4 dropped it to ~6 (the ring falls behind).
    private static let requestsInFlight = 2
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
    /// Last running total the ring's tasbih counter reported.
    @Published private(set) var ringTotal: Int?
    /// Prostration detection is running (it polls the motion sensor, see ProstrationSchedule).
    @Published private(set) var prostrationsActive = false

    /// Bumped on every triple tap on the ring; the UI starts or ends a meditation.
    @Published private(set) var gestures = 0
    /// Diagnostics: seconds between the latest ring taps, newest first.
    @Published private(set) var recentTapGaps: [TimeInterval] = []
    private var lastRingTapAt: TimeInterval?

    var source: Source {
        didSet {
            guard source != oldValue, state == .connected else { return }
            stopPolling(keepConnection: true)
            startSession()
        }
    }

    var threshold: Double {
        get { detector.threshold }
        set { detector.threshold = newValue }
    }

    private let onTap: () -> Void
    /// The meditation gesture, with how many taps it used (they are taken back off the count).
    private let onGesture: (Int) -> Void
    private let onProstration: () -> Void
    /// Called on every motion reading while prostrations are counted (keeps time-outs running).
    var onMotionTick: (() -> Void)?
    private var prostrations = ProstrationDetector.saved()
    /// Motion readings kept while calibrating prostrations.
    private var calibrationReadings: [ProstrationCalibration.Reading]?
    private var prostrationLog: [String] = []
    private var scheduleTimer: Timer?
    /// Whether the ring's 1 Hz raw stream is on. It keeps the app awake in the background.
    private var rawStreamOn = false
    private var central: CBCentralManager!
    private var ring: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var detector = TapDetector()
    private var tasbih = TasbihCounter(last: UserDefaults.standard.object(forKey: TasbihCounter.storageKey) as? Int)
    private var quickTap = QuickTapDetector(gesture: QuickTapDetector.saved)
    private var pendingWrites: [Data] = []
    private var lastReplyAt = Date.distantPast
    private var watchdog: Timer?
    private var lastReading: Vector3?
    private var freshReadings = 0
    private var rateWindowStart = Date()
    private var recordedLines: [String] = []
    private var recordingStart = Date()
    private var searchRetry: Timer?

    init(source: Source, threshold: Double, onTap: @escaping () -> Void, onGesture: @escaping (Int) -> Void,
         onProstration: @escaping () -> Void) {
        self.source = source
        self.onTap = onTap
        self.onGesture = onGesture
        self.onProstration = onProstration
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

    private func startSession() {
        detector.reset()
        send(RingPacket.stopRawStream)
        rawStreamOn = false
        send(RingPacket.cameraModeOff)
        send(RingPacket.battery)
        if clockUntil == nil { send(RingPacket.setTime(Date())) }
        send(source == .ring ? RingPacket.ringCounterOn : RingPacket.ringCounterOff)
        prostrationsActive = false
        if source == .motion { startPolling() }
        refreshProstrations()
        if let end = clockUntil {   // reconnected during a meditation
            clockUntil = nil
            if Date() < end { startMeditationClock(until: end) }
        }
        scheduleTimer?.invalidate()
        scheduleTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshProstrations()
        }
        updateRawStream()
    }

    // MARK: - Staying awake

    /// Starts prostration detection at the window start without opening the app. iOS cannot
    /// wake an app at a clock time, but it does wake it for every packet from the ring, so
    /// the ring's 1 Hz raw stream acts as the alarm clock. Off while motion polling runs:
    /// polling keeps the app awake by itself, and the stream's readings would disturb it.
    private var wantsRawStream: Bool {
        guard state == .connected, !pollingNeeded else { return false }
        if clockUntil != nil { return true }
        return ProstrationSchedule.load().mode == .window && ProstrationSchedule.autoStart
    }

    private func updateRawStream() {
        let wanted = wantsRawStream
        guard wanted != rawStreamOn else { return }
        rawStreamOn = wanted
        send(wanted ? RingPacket.startRawStream : RingPacket.stopRawStream)
        EventLog.log("ring keep-awake stream \(wanted ? "on" : "off")")
    }

    /// Settings changed (schedule, auto start): start or stop the stream accordingly.
    func scheduleChanged() {
        refreshProstrations()
        updateRawStream()
    }

    // MARK: - Sitting time on the ring

    /// While set, the ring's clock shows the time sat (it was set to 00:00 at the start).
    private var clockUntil: Date?

    /// Shows the sitting time on the ring: counter mode off so the clock page shows, clock
    /// set to 00:00 so it counts up. The 1 Hz raw stream keeps waking the app, even when
    /// the phone is locked, so the real time comes back when the meditation ends.
    func startMeditationClock(until end: Date) {
        guard state == .connected else { return }
        clockUntil = end
        send(RingPacket.ringCounterOff)
        send(RingPacket.setTime(Calendar.current.startOfDay(for: Date())))
        updateRawStream()
    }

    /// Puts the real time back and the ring counter on again.
    func stopMeditationClock() {
        guard clockUntil != nil else { return }
        clockUntil = nil
        send(RingPacket.setTime(Date()))
        updateRawStream()
        send(source == .ring ? RingPacket.ringCounterOn : RingPacket.ringCounterOff)
    }

    private func checkMeditationClock() {
        if let end = clockUntil, Date() >= end { stopMeditationClock() }
    }

    /// Motion readings are needed for motion counting, prostrations and calibration.
    private var pollingNeeded: Bool { source == .motion || prostrationsActive || calibrationReadings != nil }

    // MARK: - Prostration calibration and recording

    @Published private(set) var calibrating = false

    func startCalibration() {
        guard state == .connected else { return }
        calibrationReadings = []
        calibrating = true
        updateRawStream()
        if source != .motion && !prostrationsActive { startPolling() }
        EventLog.log("prostration calibration started")
    }

    /// Ends calibration and hands back what was recorded.
    func stopCalibration() -> [ProstrationCalibration.Reading] {
        let readings = calibrationReadings ?? []
        calibrationReadings = nil
        calibrating = false
        if !pollingNeeded { watchdog?.invalidate() }
        prostrations = ProstrationDetector.saved()
        updateRawStream()
        EventLog.log("prostration calibration stopped, \(readings.count) readings")
        return readings
    }

    /// Today's prostration-window readings as CSV, to share for tuning.
    static var prostrationRecordingURL: URL {
        let day = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withFullDate])
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("prostrations-\(day).csv")
    }

    private func logProstrationReading(_ reading: Vector3, counted: Bool) {
        let t = String(format: "%.3f", Date().timeIntervalSince1970)
        prostrationLog.append("\(t),\(reading.x),\(reading.y),\(reading.z),\(counted ? 1 : 0)")
        guard prostrationLog.count >= 50 else { return }
        flushProstrationLog()
    }

    private func flushProstrationLog() {
        guard !prostrationLog.isEmpty else { return }
        let url = Self.prostrationRecordingURL
        let data = Data((prostrationLog.joined(separator: "\n") + "\n").utf8)
        prostrationLog.removeAll()
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? (Data("t,x,y,z,counted\n".utf8) + data).write(to: url)
        }
    }

    /// Starts or stops prostration detection according to the schedule. Called on
    /// connect, every 30 s in the foreground, on app activation and on ring events.
    func refreshProstrations() {
        let active = ProstrationSchedule.load().isActive(at: Date())
        guard active != prostrationsActive, state == .connected else { return }
        prostrationsActive = active
        prostrations = ProstrationDetector.saved()
        if !active { flushProstrationLog() }
        EventLog.log("prostration detection \(active ? "on" : "off"), ring battery \(battery.map { "\($0)%" } ?? "?")")
        send(RingPacket.battery)
        updateRawStream()
        if active && source != .motion && calibrationReadings == nil { startPolling() }
        if !pollingNeeded { watchdog?.invalidate() }
    }

    /// New detector settings were saved (calibration, learning from recent days).
    func reloadProstrationSettings() {
        prostrations = ProstrationDetector.saved()
    }

    private func startPolling() {
        for _ in 0..<Self.requestsInFlight { requestReading() }
        lastReplyAt = Date()
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.restartIfStalled()
        }
    }

    private func stopPolling(keepConnection: Bool = false) {
        watchdog?.invalidate()
        watchdog = nil
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        prostrationsActive = false
        rawStreamOn = false
        pendingWrites.removeAll()
        if !keepConnection { writeChar = nil }
    }

    private func restartIfStalled() {
        guard state == .connected, pollingNeeded,
              Date().timeIntervalSince(lastReplyAt) > Self.stallTimeout else { return }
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
        checkMeditationClock()
        refreshProstrations()   // the keep-awake stream lands here once a second
        if let total = RingPacket.tasbihTotal(from: data) {
            ringTotal = total
            refreshProstrations()
            // Always track the ring's total, so switching sources never replays old taps.
            let taps = tasbih.taps(forRingTotal: total)
            UserDefaults.standard.set(total, forKey: TasbihCounter.storageKey)
            guard source == .ring else { return }
            for _ in 0..<taps { onTap() }
            if taps > 1 { EventLog.log("ring caught up \(taps) taps (total \(total))") }
            // Only a single live tap can be part of the gesture; a batch is offline catch-up.
            if taps == 1 {
                let now = ProcessInfo.processInfo.systemUptime
                if let last = lastRingTapAt {
                    recentTapGaps = Array(([now - last] + recentTapGaps).prefix(6))
                }
                lastRingTapAt = now
                quickTap.gesture = QuickTapDetector.saved
                if quickTap.tap(at: now) {
                    gestures += 1
                    onGesture(quickTap.gesture.taps)
                }
            }
        } else if pollingNeeded, let reading = RingPacket.accelerometer(from: data) {
            lastReplyAt = Date()
            requestReading()
            countRate(reading)
            calibrationReadings?.append(.init(time: ProcessInfo.processInfo.systemUptime, value: reading))
            if prostrationsActive {
                let counted = prostrations.feed(reading, at: ProcessInfo.processInfo.systemUptime)
                if counted { onProstration() }
                logProstrationReading(reading, counted: counted)
                onMotionTick?()
                refreshProstrations()   // also ends detection when the window closes
            }
            if isRecording {
                recordedLines.append(String(format: "%.3f,%d,%d,%d", Date().timeIntervalSince(recordingStart),
                                            reading.x, reading.y, reading.z))
            }
            if source == .motion, let movement = detector.feed(reading, at: ProcessInfo.processInfo.systemUptime) {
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
        EventLog.log("ring connected")
        peripheral.discoverServices([UUIDs.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        EventLog.log("ring disconnected\(error.map { ": \($0.localizedDescription)" } ?? "")")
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
        startSession()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        handle(data)
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        flushWrites()
    }
}
