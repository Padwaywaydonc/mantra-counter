import SwiftUI

/// Teaches the app one person's prostrations: stand still, then do five.
struct CalibrationView: View {
    private enum Step: Equatable {
        case intro, standing(until: Date), prostrating, result(found: Int, saved: Bool)
    }

    static let prostrations = 5
    static let standSeconds: TimeInterval = 4

    @EnvironmentObject private var ring: RingManager
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.intro
    @State private var startedAt = Date()

    var body: some View {
        VStack(spacing: 28) {
            switch step {
            case .intro:
                text("Stand as you begin a prostration, hands where they usually start.")
                text("Tap Start, stay still for \(Int(Self.standSeconds)) seconds, then do \(Self.prostrations) prostrations at your normal pace.")
                Button("Start") { start() }
                    .disabled(ring.state != .connected)
                if ring.state != .connected { text("Connect the ring first.").foregroundStyle(Theme.dim) }
            case .standing(let until):
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = max(0, Int(until.timeIntervalSince(context.date).rounded(.up)))
                    text(left > 0 ? "Stand still… \(left)" : "Now do \(Self.prostrations) prostrations")
                        .onChange(of: left) { _, value in if value == 0 { step = .prostrating } }
                }
            case .prostrating:
                text("Do \(Self.prostrations) prostrations, then tap Done.")
                Button("Done") { finish() }
            case .result(let found, let saved):
                text("Found \(found) of \(Self.prostrations).")
                text(saved ? "Saved: counting now follows your movement."
                           : "That didn't match well enough, so nothing was changed. Try again, standing still at the start.")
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

    private func start() {
        startedAt = Date()
        ring.startCalibration()
        step = .standing(until: startedAt.addingTimeInterval(Self.standSeconds))
    }

    private func finish() {
        let readings = ring.stopCalibration()
        guard let result = ProstrationCalibration.calibrate(readings, standingUntil: Self.standSeconds - 0.5) else {
            step = .result(found: 0, saved: false)
            return
        }
        // Accept when the count is close to what was done.
        let saved = abs(result.found - Self.prostrations) <= 1
        if saved { result.detector.save() }
        EventLog.log("calibration found \(result.found), saved=\(saved), minGap=\(result.detector.minGap)")
        step = .result(found: result.found, saved: saved)
    }
}
