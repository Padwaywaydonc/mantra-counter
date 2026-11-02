import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var ring: RingManager
    @AppStorage(MantraRingApp.thresholdKey) private var threshold = TapDetector.defaultThreshold

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading) {
                    Slider(value: $threshold, in: 25...90, step: 5)
                    HStack {
                        Text("Softer taps")
                        Spacer()
                        Text("\(Int(threshold))").monospacedDigit()
                        Spacer()
                        Text("Fewer false taps")
                    }
                    .font(.caption)
                    .foregroundStyle(.gray)
                }
            } header: {
                Text("Tap sensitivity")
            } footer: {
                Text("Lower counts softer taps but may count hand movement. Default \(Int(TapDetector.defaultThreshold)).")
            }

            Section("Ring") {
                LabeledContent("Name", value: ring.ringName ?? "–")
                LabeledContent("Battery", value: ring.battery.map { "\($0)%" } ?? "–")
                Button("Forget ring and search again", role: .destructive, action: ring.forgetRing)
            }

            Section {
                LabeledContent("Readings per second", value: "\(ring.readingsPerSecond)")
                if ring.isRecording {
                    Label("Recording… tap now", systemImage: "record.circle").foregroundStyle(.red)
                } else {
                    Button("Record 30 seconds") { ring.record() }
                        .disabled(ring.state != .connected)
                }
                if let url = ring.recordingURL, !ring.isRecording {
                    ShareLink("Share recording", item: url)
                }
                ForEach(ring.recentMovements, id: \.start) { movement in
                    HStack {
                        Text(movement.verdict?.rawValue ?? "–")
                            .foregroundStyle(movement.verdict == .tap ? .white : .orange)
                        Spacer()
                        Text(String(format: "%.2f s · jump %.0f · %.0f", movement.duration,
                                    movement.peakJump, movement.peakAcceleration))
                            .monospacedDigit()
                            .foregroundStyle(.gray)
                    }
                    .font(.caption)
                }
            } header: {
                Text("Diagnostics")
            } footer: {
                Text("Last 10 movements, newest first: duration · strongest jump · peak acceleration (1 g ≈ 512). "
                     + "A tap must be at most 0.5 s and stay under 800.")
            }
        }
        .navigationTitle("Settings")
        .onChange(of: threshold) { _, value in ring.threshold = value }
    }
}
