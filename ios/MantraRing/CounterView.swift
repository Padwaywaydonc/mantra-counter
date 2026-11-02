import SwiftUI

/// Main screen — pure number, like the watch app. Taps on the ring count;
/// the small −1 / +1 buttons correct a missed or extra tap.
struct CounterView: View {
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Text("\(store.todayCount)")
                .font(.system(size: 120, weight: .thin, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .animation(.snappy, value: store.todayCount)

            VStack {
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(.gray)
                Spacer()
                HStack(spacing: 48) {
                    correctionButton("minus", action: store.decrement)
                    correctionButton("plus", action: store.increment)
                }
                .padding(.bottom, 24)
            }
            .padding(.top, 8)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { HistoryView() } label: { Image(systemName: "clock") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { SettingsView() } label: { Image(systemName: "slider.horizontal.3") }
            }
        }
        .tint(.gray)
    }

    private var statusText: String {
        switch ring.state {
        case .bluetoothOff: return "Bluetooth is off"
        case .unauthorized: return "Allow Bluetooth in Settings"
        case .searching: return "Searching for ring…"
        case .connecting: return "Connecting…"
        case .connected:
            let battery = ring.battery.map { " · \($0)%" } ?? ""
            return "Ring connected\(battery)"
        }
    }

    private func correctionButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 56, height: 56)
                .overlay(Circle().stroke(Color(white: 0.25)))
        }
        .foregroundStyle(Color(white: 0.5))
    }
}
