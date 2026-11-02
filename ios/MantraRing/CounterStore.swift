import Foundation

struct DayCount: Codable, Equatable, Identifiable {
    /// ISO date, e.g. "2026-11-02".
    let day: String
    var count: Int

    var id: String { day }
}

/// Daily mantra counts, newest first, kept for 365 days — same model as the watch app.
final class CounterStore: ObservableObject {
    static let maxDays = 365
    private static let storageKey = "days"

    @Published private(set) var days: [DayCount]

    private let defaults: UserDefaults
    private let now: () -> Date
    private let calendar: Calendar

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([DayCount].self, from: data) {
            days = saved
        } else {
            days = []
        }
    }

    var todayCount: Int {
        days.first?.day == todayKey ? days[0].count : 0
    }

    func increment() { setToday(todayCount + 1) }

    func decrement() { remove(1) }

    /// Takes back taps that were a gesture, not mantras.
    func remove(_ taps: Int) { setToday(max(0, todayCount - taps)) }

    private var todayKey: String {
        let parts = calendar.dateComponents([.year, .month, .day], from: now())
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func setToday(_ count: Int) {
        let today = todayKey
        if days.first?.day == today {
            days[0].count = count
        } else {
            days.insert(DayCount(day: today, count: count), at: 0)
        }
        if days.count > Self.maxDays {
            days.removeLast(days.count - Self.maxDays)
        }
        if let data = try? JSONEncoder().encode(days) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
