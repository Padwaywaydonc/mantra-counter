import SwiftUI

/// Main screen: today's count inside a mala of 108 beads. Taps on the ring count;
/// the small −1 / +1 buttons correct a missed or extra tap. Press and hold the
/// screen for the meditation timer.
struct CounterView: View {
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager
    @EnvironmentObject private var session: MeditationSession
    @State private var editing: EditedValue?
    @State private var typed = ""

    /// A number on this screen that can be typed in after tapping it.
    private enum EditedValue: String, Identifiable {
        case mantras, prostrations, minutes
        var id: String { rawValue }
        var title: String {
            switch self {
            case .mantras: "Mantras today"
            case .prostrations: "Prostrations today"
            case .minutes: "Meditation minutes today"
            }
        }
    }

    /// The meditation screen shows while choosing or sitting; closing it cancels a choice.
    private var meditating: Binding<Bool> {
        Binding(get: { session.phase != .idle },
                set: { if !$0 { session.cancelChoice() } })
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Text(statusText)
                    .font(Theme.zen(13, weight: .light))
                    .foregroundStyle(Theme.dim)
                    .padding(.top, 8)

                VStack(spacing: 18) {
                    if ring.prostrationsActive || store.todayProstrations > 0 {
                        prostrationRow
                    }
                    meditationRow
                }
                .padding(.top, 14)

                Spacer()

                ZStack {
                    MalaView(filled: Mala.filled(for: store.todayCount))
                    VStack(spacing: 4) {
                        Text("\(store.todayCount)")
                            .accessibilityIdentifier("todayCount")
                            .font(Theme.zen(88))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                            .animation(.easeOut(duration: 0.2), value: store.todayCount)
                            .onTapGesture { edit(.mantras) }
                        Text(roundsText)
                            .font(Theme.zen(15, weight: .light))
                            .foregroundStyle(Theme.dim)
                    }
                }
                .padding(.horizontal, 24)

                Spacer()

                HStack(spacing: 48) {
                    correctionButton("minus", action: store.decrement)
                    correctionButton("plus", action: store.increment)
                }
                Text(hintText)
                    .font(Theme.zen(12, weight: .light))
                    .foregroundStyle(Theme.faint)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
            }
        }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.8) {
            session.requestStart(reason: "hold on screen")
        }
        .fullScreenCover(isPresented: meditating) {
            MeditationView().environmentObject(store).environmentObject(session)
        }
        // A new day: redraw so the counts restart at midnight even if nothing else changes.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.objectWillChange.send()
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { HistoryView() } label: { Image(systemName: "calendar") }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { session.requestStart(reason: "button") } label: {
                    Image(systemName: Theme.meditationIcon)
                }
                .accessibilityLabel("Start meditation")
                .accessibilityIdentifier("startMeditation")
                NavigationLink { SettingsView() } label: { Image(systemName: "slider.horizontal.3") }
            }
        }
        .tint(Theme.dim)
        .alert(editing?.title ?? "", isPresented: Binding(get: { editing != nil },
                                                         set: { if !$0 { editing = nil } })) {
            TextField("0", text: $typed).keyboardType(.numberPad)
            Button("Save") { saveTyped() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func edit(_ value: EditedValue) {
        switch value {
        case .mantras: typed = "\(store.todayCount)"
        case .prostrations: typed = "\(store.todayProstrations)"
        case .minutes: typed = "\(store.todayMeditationMinutes)"
        }
        editing = value
    }

    private func saveTyped() {
        defer { editing = nil }
        guard let value = Int(typed.filter(\.isNumber)), let editing else { return }
        switch editing {
        case .mantras: store.setTodayCount(value)
        case .prostrations: store.setTodayProstrations(value)
        case .minutes: store.setTodayMeditation(minutes: value)
        }
        EventLog.log("typed \(editing.rawValue) = \(value)")
    }

    private var hintText: String {
        switch QuickTapDetector.saved {
        case .off: "meditation: the figure above, or hold the screen"
        case .double: "meditation: the figure above, or tap the ring twice quickly"
        case .triple: "meditation: the figure above, or tap the ring 3× quickly"
        }
    }

    /// Today's meditation minutes, with ±5 for sittings without the app or started by accident.
    private var meditationRow: some View {
        HStack(spacing: 14) {
            smallButton("minus") { store.adjustMeditation(minutes: -5) }
            HStack(spacing: 6) {
                Image(systemName: Theme.meditationIcon).font(.system(size: 14, weight: .light))
                Text("\(store.todayMeditationMinutes) min")
                    .font(Theme.zen(20, weight: .light))
                    .monospacedDigit()
            }
            .contentShape(Rectangle())
            .onTapGesture { edit(.minutes) }
            .foregroundStyle(Theme.ink)
            smallButton("plus") { store.adjustMeditation(minutes: 5) }
        }
        .overlay(alignment: .bottom) {
            Text("meditation").font(Theme.zen(11, weight: .light)).foregroundStyle(Theme.dim)
                .fixedSize().offset(y: 18)
        }
        .padding(.bottom, 14)
    }

    /// Today's prostrations with quick corrections; "counting" while detection runs.
    private var prostrationRow: some View {
        HStack(spacing: 18) {
            smallButton("minus", action: store.removeProstration)
            HStack(spacing: 8) {
                ProstrationIcon(height: 14)
                Text("\(store.todayProstrations) / \(ProstrationLiveActivity.goal)")
                    .font(Theme.zen(22, weight: .light))
                    .monospacedDigit()
            }
            .contentShape(Rectangle())
            .onTapGesture { edit(.prostrations) }
            .foregroundStyle(Theme.ink)
            smallButton("plus", action: store.addProstration)
        }
        .overlay(alignment: .bottom) {
            Text(ring.prostrationsActive ? "prostrations · counting" : "prostrations")
                .font(Theme.zen(11, weight: .light))
                .foregroundStyle(Theme.dim)
                .fixedSize()
                .offset(y: 18)
        }
        .padding(.bottom, 14)
    }

    private func smallButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .light))
                .frame(width: 28, height: 28)
                .overlay(Circle().stroke(Theme.faint))
        }
        .foregroundStyle(Theme.dim)
    }

    private var roundsText: String {
        let rounds = Mala.rounds(for: store.todayCount)
        return rounds == 0 ? "today" : "\(rounds) \(rounds == 1 ? "mala" : "malas")"
    }

    private var statusText: String {
        if MantraRingApp.isScreenshotDemo { return "ring connected · 82%" }
        switch ring.state {
        case .bluetoothOff: return "Bluetooth is off"
        case .unauthorized: return "Allow Bluetooth in Settings"
        case .searching: return "searching for ring"
        case .connecting: return "connecting"
        case .connected:
            let battery = ring.battery.map { " · \($0)%" } ?? ""
            return "ring connected\(battery)"
        }
    }

    private func correctionButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .ultraLight))
                .frame(width: 48, height: 48)
                .overlay(Circle().stroke(Theme.faint))
        }
        .foregroundStyle(Theme.dim)
    }
}
