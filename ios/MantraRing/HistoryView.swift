import SwiftUI

/// Daily counts, newest first: the date and how many mantras.
struct HistoryView: View {
    @EnvironmentObject private var store: CounterStore

    var body: some View {
        List {
            if store.days.isEmpty {
                Text("No history yet").font(Theme.zen(17, weight: .light)).foregroundStyle(Theme.dim)
            }
            ForEach(Array(store.days.enumerated()), id: \.element.id) { index, day in
                HStack(alignment: .firstTextBaseline) {
                    Text(Self.label(for: day.day))
                        .font(Theme.zen(17, weight: .light))
                    Spacer()
                    if day.prostrations > 0 {
                        Label("\(day.prostrations)", systemImage: Theme.prostrationIcon)
                            .font(Theme.zen(14, weight: .light))
                            .padding(.trailing, 10)
                    }
                    if day.meditationMinutes > 0 {
                        Label("\(day.meditationMinutes) min", systemImage: Theme.meditationIcon)
                            .font(Theme.zen(14, weight: .light))
                            .labelStyle(.titleAndIcon)
                            .padding(.trailing, 10)
                    }
                    Text("\(day.count)")
                        .font(Theme.zen(22, weight: .light))
                        .monospacedDigit()
                    Text(day.count == 1 ? "mantra" : "mantras")
                        .font(Theme.zen(13, weight: .light))
                        .foregroundStyle(Theme.dim)
                }
                .foregroundStyle(index == 0 ? Theme.ink : Theme.dim)
                .listRowBackground(Theme.background)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("History")
    }

    /// "2026-11-02" → "Monday 2 November" (year added when it isn't this year).
    static func label(for day: String, today: Date = Date(), locale: Locale = .current) -> String {
        let parser = DateFormatter()
        parser.calendar = Calendar(identifier: .gregorian)
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: day) else { return day }

        let sameYear = Calendar.current.isDate(date, equalTo: today, toGranularity: .year)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(sameYear ? "EEEEdMMMM" : "EEEEdMMMMyyyy")
        return formatter.string(from: date)
    }
}
