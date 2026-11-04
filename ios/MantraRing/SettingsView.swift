import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var ring: RingManager
    @EnvironmentObject private var store: CounterStore
    @AppStorage(MantraRingApp.thresholdKey) private var threshold = TapDetector.defaultThreshold
    @AppStorage(MantraRingApp.sourceKey) private var source = RingManager.Source.ring
    @AppStorage(Palette.key) private var palette = Palette.current
    @AppStorage(MeditationTimer.ringClockKey) private var ringClock = false
    @AppStorage(QuickTapDetector.gestureKey) private var gesture = QuickTapDetector.Gesture.double
    @AppStorage(Chime.styleKey) private var sound = Chime.Style.bell
    @AppStorage(ProstrationLiveActivity.goalKey) private var prostrationGoal = ProstrationLiveActivity.defaultGoal
    @AppStorage(ProstrationSchedule.modeKey) private var prostrationMode = ProstrationSchedule.Mode.window
    @AppStorage(ProstrationSchedule.startKey) private var prostrationStart = ProstrationSchedule.defaultStart
    @AppStorage(ProstrationSchedule.endKey) private var prostrationEnd = ProstrationSchedule.defaultEnd

    var body: some View {
        Form {
            Section {
                Picker("Count from", selection: $source) {
                    Text("Ring counter").tag(RingManager.Source.ring)
                    Text("Motion").tag(RingManager.Source.motion)
                }
                .pickerStyle(.segmented)
                if source == .ring {
                    LabeledContent("Ring total", value: ring.ringTotal.map(String.init) ?? "tap the ring")
                    LabeledContent("Today in the app", value: "\(store.todayCount)")
                    if let total = ring.ringTotal, total != store.todayCount {
                        Button("Set today to the ring's total (\(total))") { store.setTodayCount(total) }
                    }
                }
            } header: {
                Text("Counting")
            } footer: {
                Text(source == .ring
                     ? "Exact: the ring counts every tap itself and shows the number on its screen. Close QRing if it is open — the ring takes one app at a time."
                     : "Fallback without tasbih: taps are guessed from motion and some soft taps are missed.")
            }

            if source == .motion {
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
            }

            Section {
                Picker("Start or end on the ring", selection: $gesture) {
                    Text("Off").tag(QuickTapDetector.Gesture.off)
                    Text("2 quick taps").tag(QuickTapDetector.Gesture.double)
                    Text("3 quick taps").tag(QuickTapDetector.Gesture.triple)
                }
                Picker("Sound", selection: $sound) {
                    Text("Bell").tag(Chime.Style.bell)
                    Text("Chukpi").tag(Chime.Style.chukpi)
                }
                Toggle("Show sitting time on the ring", isOn: $ringClock)
            } header: {
                Text("Meditation")
            } footer: {
                Text("The ring's clock starts at 00:00 and counts up while you sit; the real time comes back "
                     + "when the meditation ends. Meanwhile the ring doesn't count taps, so end with the phone "
                     + "or let the time run out.")
            }

            Section {
                Picker("Detect", selection: $prostrationMode) {
                    Text("Off").tag(ProstrationSchedule.Mode.off)
                    Text("Daily").tag(ProstrationSchedule.Mode.window)
                    Text("Always").tag(ProstrationSchedule.Mode.always)
                }
                .pickerStyle(.segmented)
                if prostrationMode == .window {
                    DatePicker("From", selection: timeBinding($prostrationStart), displayedComponents: .hourAndMinute)
                    DatePicker("Until", selection: timeBinding($prostrationEnd), displayedComponents: .hourAndMinute)
                }
                Stepper("Goal: \(prostrationGoal)", value: $prostrationGoal, in: 9...1080, step: 9)
                NavigationLink("Calibrate to my prostrations") { CalibrationView() }
                if FileManager.default.fileExists(atPath: RingManager.prostrationRecordingURL.path) {
                    ShareLink("Share today's prostration recording", item: RingManager.prostrationRecordingURL)
                }
                LabeledContent("Now", value: ring.prostrationsActive ? "counting" : "off")
            } header: {
                Text("Prostrations")
            } footer: {
                Text("Counts full prostrations from the ring's motion sensor: standing, then lying stretched out. "
                     + "This keeps the ring's radio busy, so it runs only in the daily window. "
                     + "A notification at the start time opens the app and begins counting.")
            }

            Section("Colours") {
                Picker("Style", selection: $palette) {
                    ForEach(Palette.allCases) { style in
                        HStack(spacing: 12) {
                            Circle().fill(style.swatch).frame(width: 14, height: 14)
                            Text(style.name)
                        }
                        .tag(style)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section("Ring") {
                LabeledContent("Name", value: ring.ringName ?? "–")
                LabeledContent("Battery", value: ring.battery.map { "\($0)%" } ?? "–")
                Button("Forget ring and search again", role: .destructive, action: ring.forgetRing)
            }

            Section {
                LabeledContent("Meditation gestures seen", value: "\(ring.gestures)")
                LabeledContent("Last tap gaps (s)",
                               value: ring.recentTapGaps.map { String(format: "%.2f", $0) }.joined(separator: " · "))
                LabeledContent("Readings per second", value: "\(ring.readingsPerSecond)")
                if ring.isRecording {
                    Label("Recording… tap now", systemImage: "record.circle").foregroundStyle(.red)
                } else {
                    Button("Record 30 seconds") { ring.record() }
                        .disabled(ring.state != .connected || source != .motion)
                }
                ShareLink("Share diagnostic log", item: EventLog.url)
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
        .onChange(of: source) { _, value in ring.source = value }
        .onChange(of: palette) { _, style in
            // iOS shows its own short "icon changed" message.
            guard UIApplication.shared.supportsAlternateIcons,
                  UIApplication.shared.alternateIconName != style.appIconName else { return }
            UIApplication.shared.setAlternateIconName(style.appIconName)
        }
        .onChange(of: ProstrationSchedule(mode: prostrationMode, start: prostrationStart, end: prostrationEnd)) {
            _, schedule in
            schedule.scheduleReminder()
            ring.refreshProstrations()
        }
    }

    /// Edits minutes-after-midnight with a time picker.
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60,
                                         second: 0, of: Date()) ?? Date() },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            })
    }
}
