import ActivityKit
import Foundation

/// Starts, updates and ends the lock-screen countdown for a meditation.
/// Updates come from ring taps, which also arrive while the phone is locked.
enum MeditationLiveActivity {
    private static var activity: Activity<MeditationAttributes>?
    private static var end = Date()
    private static var countAtStart = 0

    static func start(end: Date, todayCount: Int) {
        stop()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        self.end = end
        countAtStart = todayCount
        let state = MeditationAttributes.ContentState(end: end, mantras: 0)
        activity = try? Activity.request(
            attributes: MeditationAttributes(start: Date()),
            content: ActivityContent(state: state, staleDate: end))
    }

    static func update(todayCount: Int) {
        guard let activity else { return }
        let state = MeditationAttributes.ContentState(end: end, mantras: max(0, todayCount - countAtStart))
        Task { await activity.update(ActivityContent(state: state, staleDate: end)) }
    }

    static func stop() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
