import SwiftUI

/// Teaches the app one person's prostrations: get ready, stand still, then do five.
/// Sound and vibration cues mark each step, so the phone can be put away first.
struct CalibrationView: View {
    private enum Step: Equatable {
        case intro, gettingReady(until: Date), standing(until: Date), prostrating, result(found: Int, saved: Bool)
    }

    static let prostrations = 5
    static let readySeconds: TimeInterval = 6
    static let standSeconds: TimeInterval = 3

    static var recordingURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("calibration.csv")
    }

    @EnvironmentObject private var ring: RingManager
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.intro

    var body: some View {
        VStack(spacing: 28) {
            switch step {
            case .intro:
                text("Tap Start, put the phone down and stand as you begin a prostration.")
                text("At the first sound stand still for \(Int(Self.standSeconds)) seconds. At the second sound do \(Self.prostrations) prostrations at your normal pace, then tap Done.")
                Button("Start") { start() }
                    .disabled(ring.state != .connected)
                if ring.state != .connected { text("Connect the ring first.").foregroundStyle(Theme.dim) }
            case .gettingReady(let until):
                countdown(until, label: "Get ready") {
                    Chime.playStart()
                    step = .standing(until: Date().addingTimeInterval(Self.standSeconds))
                }
            case .standing(let until):
                countdown(until, label: "Stand still") {
                    Chime.playStart()
                    step = .prostrating
                }
            case .prostrating:
                text("Do \(Self.prostrations) prostrations, then tap Done.")
                Button("Done") { finish() }
            case .result(let found, let saved):
                text("Found \(found) of \(Self.prostrations).")
                text(saved ? "Saved: counting now follows your movement."
                           : "That didn't match well enough, so nothing was changed.")
                if !saved {
                    ShareLink("Share calibration data", item: Self.recordingURL)
                }
                Button("Try again") { step = .intro }
                Button("Close") { dismiss() }
            }
        }
        .font(Theme.zen(18, weight: .light))
        .foregroundStyle(Theme.ink)
        .padding(32)
        .navigationTitle("Calibrate")
        .onDisappear { if ring.calibrating { _ = ring.stopCalibration() } }
    }

    private func text(_ s: String) -> some View {
        Text(s).multilineTextAlignment(.center)
    }

    private func countdown(_ until: Date, label: String, then next: @escaping () -> Void) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(until.timeIntervalSince(context.date).rounded(.up)))
            text("\(label)… \(left)")
                .monospacedDigit()
                .onChange(of: left) { _, value in if value == 0 { next() } }
        }
    }

    private func start() {
        step = .gettingReady(until: Date().addingTimeInterval(Self.readySeconds))
        // Record from the start; the still stand is found in the data afterwards.
        ring.startCalibration()
    }

    private func finish() {
        let readings = ring.stopCalibration()
        save(readings)
        // The stand is measured from the moment the first cue sounded.
        let readyOffset = Self.readySeconds
        let fromCue = readings.drop { readings.first.map { r in $0.time - r.time < readyOffset } ?? false }
        let result = ProstrationCalibration.calibrate(Array(fromCue), standingUntil: Self.standSeconds,
                                                      expected: Self.prostrations)
        let found = result?.found ?? 0
        let saved = result != nil && abs(found - Self.prostrations) <= 1
        if saved, let result { result.detector.save() }
        EventLog.log("calibration: \(readings.count) readings, found \(found), saved=\(saved)")
        step = .result(found: found, saved: saved)
    }

    private func save(_ readings: [ProstrationCalibration.Reading]) {
        let lines = ["t,x,y,z"] + readings.map { String(format: "%.3f,%d,%d,%d", $0.time, $0.value.x, $0.value.y, $0.value.z) }
        try? lines.joined(separator: "\n").write(to: Self.recordingURL, atomically: true, encoding: .utf8)
    }
}
