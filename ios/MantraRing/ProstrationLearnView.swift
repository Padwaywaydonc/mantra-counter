import SwiftUI

/// Tunes prostration counting from recent days: each recorded day with what the app
/// counted and what was really done (today's total in the app, editable), then a search
/// for the settings that come closest on all days together.
struct ProstrationLearnView: View {
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager

    private struct Row: Identifiable {
        let day: ProstrationRecordings.Day
        var actual: Int
        var included: Bool
        var id: String { day.day }
    }

    @State private var rows: [Row] = []
    @State private var loading = true
    @State private var working = false
    @State private var result: ProstrationTuner.Result?
    @State private var resultDays: [String] = []
    @State private var saved = false

    var body: some View {
        List {
            if loading {
                ProgressView("Reading recordings")
            } else if rows.isEmpty {
                Text("No recordings yet. They are made while prostrations are counted in the daily window.")
                    .foregroundStyle(.secondary)
            } else {
                Section {
                    ForEach($rows) { $row in
                        HStack {
                            Toggle(isOn: $row.included) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(label(row.day.day))
                                    Text("app counted \(row.day.appCounted)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .toggleStyle(.button)
                            .buttonStyle(.plain)
                            Spacer()
                            TextField("done", value: $row.actual, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 60)
                            Text("done").foregroundStyle(.secondary)
                        }
                        .opacity(row.included ? 1 : 0.4)
                    }
                } header: {
                    Text("Recorded days")
                } footer: {
                    Text("Check how many you really did each day; tap a date to leave that day out "
                         + "(for example when you prostrated outside the window).")
                }

                Section {
                    Button(working ? "Searching…" : "Find the best settings") { learn() }
                        .disabled(working || !rows.contains { $0.included })
                }

                if let result {
                    resultSection(result)
                }
            }
        }
        .navigationTitle("Learn")
        .task { await load() }
    }

    @ViewBuilder
    private func resultSection(_ result: ProstrationTuner.Result) -> some View {
        Section {
            ForEach(resultDays.indices, id: \.self) { i in
                LabeledContent(label(resultDays[i]),
                               value: "\(result.foundBefore[i]) → \(result.found[i]) of \(result.actuals[i])")
            }
            LabeledContent("Missed or extra, all days", value: "\(result.errorBefore) → \(result.error)")
            if saved {
                Label("Saved – counting uses these settings now", systemImage: "checkmark")
            } else {
                Button("Use these settings") {
                    result.detector.save()
                    ring.reloadProstrationSettings()
                    EventLog.log("prostration settings learned from \(resultDays.count) days, "
                                 + "error \(result.errorBefore) -> \(result.error)")
                    saved = true
                }
                .disabled(result.error >= result.errorBefore)
            }
        } header: {
            Text("Result: now → learned")
        } footer: {
            Text(result.error >= result.errorBefore
                 ? "The current settings already fit best."
                 : settingsText(result.detector))
        }
    }

    private func load() async {
        let totals = Dictionary(store.days.map { ($0.day, $0.prostrations) }, uniquingKeysWith: { a, _ in a })
        let days = await Task.detached { ProstrationRecordings.recent() }.value
        rows = days.map { Row(day: $0, actual: totals[$0.day] ?? $0.appCounted, included: true) }
        loading = false
    }

    private func learn() {
        working = true
        saved = false
        let chosen = rows.filter(\.included)
        let current = ProstrationDetector.saved()
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> ProstrationTuner.Result? in
                let days = chosen.map {
                    ProstrationTuner.Day(label: $0.day.day, readings: ProstrationRecordings.parse($0.day.url).readings,
                                         actual: $0.actual)
                }
                return ProstrationTuner.tune(days, current: current)
            }.value
            self.result = result
            resultDays = chosen.map(\.day.day)
            working = false
        }
    }

    private func label(_ day: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: day) else { return day }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func settingsText(_ d: ProstrationDetector) -> String {
        String(format: "Hand poses %@ then %@, within %.0f°, held %.1f s, at most %.0f s apart, "
               + "counts at least %.1f s apart.", describe(d.poseA), describe(d.poseB),
               d.nearAngle, d.hold, d.within, d.minGap)
    }

    private func describe(_ pose: Vector3) -> String {
        "(\(pose.x), \(pose.y), \(pose.z))"
    }
}
