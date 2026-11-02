import SwiftUI

/// Daily counts, newest first. Today in white, older days in gray — as on the watch.
struct HistoryView: View {
    @EnvironmentObject private var store: CounterStore

    var body: some View {
        List {
            if store.days.isEmpty {
                Text("No history yet").foregroundStyle(.gray)
            }
            ForEach(Array(store.days.enumerated()), id: \.element.id) { index, day in
                HStack {
                    Text(Self.label(for: day.day))
                    Spacer()
                    Text("\(day.count)").monospacedDigit()
                }
                .foregroundStyle(index == 0 ? .white : .gray)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("History")
    }

    /// "2026-11-02" → "11/2", the watch app's date style.
    static func label(for day: String) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return day }
        return "\(parts[1])/\(parts[2])"
    }
}
