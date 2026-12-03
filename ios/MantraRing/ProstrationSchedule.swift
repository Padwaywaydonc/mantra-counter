import Foundation
import UserNotifications

/// When prostration detection runs. It polls the ring's motion sensor, which costs
/// ring battery, so by default only in a daily window (07:30–08:30).
struct ProstrationSchedule: Equatable {
    enum Mode: String, CaseIterable {
        case off, window, always
    }

    static let modeKey = "prostrationMode"
    static let startKey = "prostrationStart"
    static let endKey = "prostrationEnd"
    static let defaultStart = 7 * 60 + 30
    static let defaultEnd = 8 * 60 + 30
    private static let reminderID = "prostration-reminder"
    static let autoStartKey = "prostrationAutoStart"

    /// Detection starts by itself at the window start (see RingManager's keep-awake stream).
    /// Off: a daily notification instead, to tap.
    static var autoStart: Bool {
        get { UserDefaults.standard.object(forKey: autoStartKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoStartKey) }
    }

    var mode: Mode
    /// Minutes after midnight.
    var start: Int
    var end: Int

    static func load(_ defaults: UserDefaults = .standard) -> ProstrationSchedule {
        ProstrationSchedule(
            mode: defaults.string(forKey: modeKey).flatMap(Mode.init(rawValue:)) ?? .window,
            start: defaults.object(forKey: startKey) as? Int ?? defaultStart,
            end: defaults.object(forKey: endKey) as? Int ?? defaultEnd)
    }

    func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        switch mode {
        case .off: return false
        case .always: return true
        case .window:
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            let now = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            return start <= end ? (start..<end).contains(now) : (now >= start || now < end)
        }
    }

    /// Without auto start, a daily notification at the window start: tapping it opens the
    /// app, which starts detection (iOS doesn't let an app wake itself at a clock time).
    func scheduleReminder() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.reminderID])
        guard mode == .window, !Self.autoStart else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Prostrations"
            content.body = "Tap to start counting."
            let when = DateComponents(hour: start / 60, minute: start % 60)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
            center.add(UNNotificationRequest(identifier: Self.reminderID, content: content, trigger: trigger))
        }
    }
}
