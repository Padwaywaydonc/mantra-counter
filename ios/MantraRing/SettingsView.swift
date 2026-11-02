import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var ring: RingManager
    @AppStorage(MantraRingApp.thresholdKey) private var threshold = TapDetector.defaultThreshold

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading) {
                    Slider(value: $threshold, in: 25...120, step: 5)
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
        }
        .navigationTitle("Settings")
        .onChange(of: threshold) { _, value in ring.threshold = value }
    }
}
