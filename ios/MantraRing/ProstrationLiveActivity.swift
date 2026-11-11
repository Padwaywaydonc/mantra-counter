import ActivityKit
import Foundation
import UIKit
import UserNotifications

/// Lock-screen progress while prostrating ("37 / 108"), a bell at the goal, and gone
/// again after two quiet minutes. Driven by prostration events and by motion readings,
/// which keep arriving while the phone is locked.
enum ProstrationLiveActivity {
    static let goalKey = "prostrationGoal"
    static let defaultGoal = 108
    static let idleTimeout: TimeInterval = 120
    private static let goalNotificationID = "prostration-goal"
    private static let progressNotificationID = "prostration-progress"

    private static var activity: Activity<ProstrationAttributes>?
    private static var lastProstrationAt = Date.distantPast

    static var goal: Int {
        let saved = UserDefaults.standard.integer(forKey: goalKey)
        return saved > 0 ? saved : defaultGoal
    }

    /// Called after each counted prostration with today's total.
    static func counted(_ count: Int) {
        lastProstrationAt = Date()
        let state = ProstrationAttributes.ContentState(count: count)
        let stale = lastProstrationAt.addingTimeInterval(idleTimeout)
        if let activity {
            Task { await activity.update(ActivityContent(state: state, staleDate: stale)) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(attributes: ProstrationAttributes(goal: goal),
                                             content: ActivityContent(state: state, staleDate: stale))
        }
        if UIApplication.shared.applicationState != .active { showProgressNotification(count) }
        if count == goal { announceGoal() }
    }

    /// With the phone locked a Live Activity cannot be started (iOS allows that only in the
    /// foreground), so a notification shows the count and is replaced on every count. It has
    /// no sound but lights the screen, so the count can be seen at a glance.
    private static func showProgressNotification(_ count: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Prostrations"
        content.body = "\(count) / \(goal)"
        content.sound = nil
        content.interruptionLevel = .active
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: progressNotificationID, content: content, trigger: nil))
    }

    /// Ends the lock-screen progress once nothing has been counted for a while.
    static func endIfIdle() {
        guard Date().timeIntervalSince(lastProstrationAt) > idleTimeout else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [progressNotificationID])
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private static func announceGoal() {
        if UIApplication.shared.applicationState == .active {
            Chime.playEnd()
            return
        }
        // In the background a notification is the only way to ring the bell.
        let content = UNMutableNotificationContent()
        content.title = "\(goal) prostrations"
        content.body = "Goal reached."
        content.sound = UNNotificationSound(named: UNNotificationSoundName(Chime.endSoundFile))
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: goalNotificationID, content: content, trigger: nil))
    }
}
