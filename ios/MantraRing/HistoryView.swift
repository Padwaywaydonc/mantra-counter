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
                row(day)
                    .foregroundStyle(index == 0 ? Theme.ink : Theme.dim)
                    .listRowBackground(Theme.background)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("History")
    }

    /// Date and mantras on the first line; prostrations and meditation, when there were any, below.
    private func row(_ day: DayCount) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(Self.label(for: day.day))
                    .font(Theme.zen(17, weight: .light))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 12)
                MalaIcon(size: 13)
                    .foregroundStyle(Theme.dim)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                Text("\(day.count)")
                    .font(Theme.zen(22, weight: .light))
                    .monospacedDigit()
                Text(day.count == 1 ? "mantra" : "mantras")
                    .font(Theme.zen(13, weight: .light))
                    .foregroundStyle(Theme.dim)
            }
            if day.prostrations > 0 || day.meditationMinutes > 0 {
                HStack(spacing: 22) {
                    if day.prostrations > 0 {
                        HStack(spacing: 7) {
                            ProstrationIcon(height: 10)
                            Text("\(day.prostrations) prostrations")
                        }
                    }
                    if day.meditationMinutes > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: Theme.meditationIcon)
                            Text("\(day.meditationMinutes) min")
                        }
                    }
                }
                .font(Theme.zen(14, weight: .light))
                .foregroundStyle(Theme.dim)
            }
        }
        .padding(.vertical, 4)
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
