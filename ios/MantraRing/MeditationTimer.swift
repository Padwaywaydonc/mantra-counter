import Foundation
import UserNotifications

/// A countdown that survives the app going to the background: it keeps an end
/// date rather than ticking, and schedules a notification for the end.
final class MeditationTimer: ObservableObject {
    static let choices = [5, 10, 15, 20, 25, 30]
    static let minutesKey = "meditationMinutes"
    /// Option: show the sitting time on the ring's clock instead of its counter.
    static let ringClockKey = "meditationRingClock"
    private static let notificationID = "meditation-end"

    @Published private(set) var endDate: Date?
    @Published private(set) var duration: TimeInterval = 0

    private let now: () -> Date
    private let notifies: Bool

    init(now: @escaping () -> Date = Date.init, notifies: Bool = true) {
        self.now = now
        self.notifies = notifies
    }

    var isRunning: Bool { endDate != nil }

    func remaining() -> TimeInterval {
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(now()))
    }

    /// 0 at the start, 1 when done.
    func progress() -> Double {
        guard duration > 0 else { return 0 }
        return 1 - remaining() / duration
    }

    var isFinished: Bool { isRunning && remaining() == 0 }

    /// Whole minutes sat so far (all of them once finished).
    func elapsedMinutes() -> Int {
        guard isRunning else { return 0 }
        return Int((duration - remaining()) / 60)
    }

    func start(minutes: Int) {
        duration = TimeInterval(minutes * 60)
        endDate = now().addingTimeInterval(duration)
        if notifies { scheduleNotification(after: duration) }
    }

    func stop(cancelNotification: Bool = true) {
        endDate = nil
        guard notifies, cancelNotification else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }

    static func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func scheduleNotification(after seconds: TimeInterval) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Meditation complete"
            content.sound = UNNotificationSound(named: UNNotificationSoundName(Chime.endSoundFile))
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
        }
    }
}
