import Foundation

struct DayCount: Codable, Equatable, Identifiable {
    /// ISO date, e.g. "2026-11-02".
    let day: String
    var count: Int
    var meditationMinutes = 0
    var prostrations = 0

    var id: String { day }

    init(day: String, count: Int, meditationMinutes: Int = 0, prostrations: Int = 0) {
        self.day = day
        self.count = count
        self.meditationMinutes = meditationMinutes
        self.prostrations = prostrations
    }

    /// Days saved before meditation minutes existed have no such key.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(String.self, forKey: .day)
        count = try c.decode(Int.self, forKey: .count)
        meditationMinutes = try c.decodeIfPresent(Int.self, forKey: .meditationMinutes) ?? 0
        prostrations = try c.decodeIfPresent(Int.self, forKey: .prostrations) ?? 0
    }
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

    var todayMeditationMinutes: Int {
        days.first?.day == todayKey ? days[0].meditationMinutes : 0
    }

    var todayProstrations: Int {
        days.first?.day == todayKey ? days[0].prostrations : 0
    }

    func increment() { updateToday { $0.count += 1 } }

    func addProstration() { updateToday { $0.prostrations += 1 } }

    func removeProstration() { updateToday { $0.prostrations = max(0, $0.prostrations - 1) } }

    func decrement() { remove(1) }

    /// Takes back taps that were a gesture, not mantras.
    func remove(_ taps: Int) { updateToday { $0.count = max(0, $0.count - taps) } }

    /// Takes over a count from elsewhere, e.g. the ring's own total.
    func setTodayCount(_ count: Int) { updateToday { $0.count = max(0, count) } }

    /// Typed-in totals for today, e.g. after prostrating or sitting without the ring.
    func setTodayProstrations(_ count: Int) { updateToday { $0.prostrations = max(0, count) } }

    func setTodayMeditation(minutes: Int) { updateToday { $0.meditationMinutes = max(0, minutes) } }

    /// Corrects today's meditation minutes (never below zero).
    func adjustMeditation(minutes: Int) { updateToday { $0.meditationMinutes = max(0, $0.meditationMinutes + minutes) } }

    func addMeditation(minutes: Int) {
        guard minutes > 0 else { return }
        updateToday { $0.meditationMinutes += minutes }
    }

    private var todayKey: String {
        let parts = calendar.dateComponents([.year, .month, .day], from: now())
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func updateToday(_ change: (inout DayCount) -> Void) {
        let today = todayKey
        if days.first?.day != today {
            days.insert(DayCount(day: today, count: 0), at: 0)
        }
        change(&days[0])
        if days.count > Self.maxDays {
            days.removeLast(days.count - Self.maxDays)
        }
        if let data = try? JSONEncoder().encode(days) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
