import SwiftUI

/// Main screen: today's count inside a mala of 108 beads. Taps on the ring count;
/// the small −1 / +1 buttons correct a missed or extra tap. Press and hold the
/// screen for the meditation timer.
struct CounterView: View {
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager
    @State private var meditating = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Text(statusText)
                    .font(Theme.zen(13, weight: .light))
                    .foregroundStyle(Theme.dim)
                    .padding(.top, 8)

                if ring.prostrationsActive || store.todayProstrations > 0 {
                    prostrationRow.padding(.top, 14)
                }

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
                Text("hold, or tap the ring 3× quickly, for meditation")
                    .font(Theme.zen(12, weight: .light))
                    .foregroundStyle(Theme.faint)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
            }
        }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.8) {
            meditating = true
        }
        .onChange(of: ring.tripleTaps) {
            guard !meditating else { return }
            meditating = true
        }
        .fullScreenCover(isPresented: $meditating) {
            MeditationView().environmentObject(store).environmentObject(ring)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { HistoryView() } label: { Image(systemName: "calendar") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { SettingsView() } label: { Image(systemName: "slider.horizontal.3") }
            }
        }
        .tint(Theme.dim)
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
