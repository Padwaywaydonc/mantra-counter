import Foundation
import UIKit
import UserNotifications

/// Runs a meditation independently of what is on screen, so it also works with the phone
/// locked: a 10 s window to choose the duration (on screen, or with notification buttons),
/// then sitting with sounds, lock-screen countdown, optional ring clock and the minutes kept.
final class MeditationSession: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case choosing(deadline: Date)
        case sitting
    }

    static let choiceWindow: TimeInterval = 10
    /// A finish noticed later than this (app was asleep) gets no sound: the notification rang.
    private static let lateFinish: TimeInterval = 5
    private static let choiceNotificationID = "meditation-choice"
    private static let startNotificationID = "meditation-start"
    private static let category = "meditation-choice"
    static let quickChoices = MeditationTimer.choices

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var countAtStart = 0
    let timer = MeditationTimer()

    private let store: CounterStore
    private weak var ring: RingManager?
    private var autoStart: DispatchWorkItem?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    init(store: CounterStore) {
        self.store = store
        super.init()
        let actions = Self.quickChoices.map {
            UNNotificationAction(identifier: "min-\($0)", title: "\($0) min", options: [])
        } + [UNNotificationAction(identifier: "cancel", title: "Cancel", options: [.destructive])]
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: actions,
                                                                 intentIdentifiers: [])])
        center.delegate = self
    }

    func attach(_ ring: RingManager) { self.ring = ring }

    var minutes: Int {
        get { UserDefaults.standard.object(forKey: MeditationTimer.minutesKey) as? Int ?? 10 }
        set { UserDefaults.standard.set(newValue, forKey: MeditationTimer.minutesKey) }
    }

    private var isForeground: Bool { UIApplication.shared.applicationState == .active }

    // MARK: - Starting

    /// The ring gesture: open the choice, or start right away while choosing. It never ends a
    /// sitting: that happened by accident too often; the time or the End button ends it.
    func ringGesture() {
        EventLog.log("ring gesture in phase \(phase)")
        switch phase {
        case .idle: requestStart(reason: "ring gesture")
        case .choosing: begin(reason: "ring gesture while choosing")
        case .sitting: EventLog.log("ring gesture ignored while sitting")
        }
    }

    var isSitting: Bool { phase == .sitting }

    /// Opens the 10 s choice. On screen the picker shows; when locked a notification with
    /// duration buttons appears at once and the last duration starts after the countdown.
    func requestStart(reason: String) {
        guard phase == .idle else { return }
        let deadline = Date().addingTimeInterval(Self.choiceWindow)
        phase = .choosing(deadline: deadline)
        EventLog.log("choice opened (\(reason)), foreground=\(isForeground)")
        if !isForeground { postChoiceNotification() }
        holdBackgroundTime()
        let work = DispatchWorkItem { [weak self] in
            guard let self, case .choosing = self.phase else { return }
            self.begin(reason: "no choice within 10 s")
        }
        autoStart = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.choiceWindow, execute: work)
    }

    /// From the lock-screen button: stays in the intent until the sitting has begun, because
    /// iOS lets a locked phone start the lock-screen countdown only from inside that intent.
    func startFromLockScreen() async {
        requestStart(reason: "lock screen button")
        let giveUp = Date().addingTimeInterval(Self.choiceWindow + 5)
        while case .choosing = phase, Date() < giveUp {
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    func choose(_ minutes: Int) {
        self.minutes = minutes
        begin(reason: "chose \(minutes) min")
    }

    func cancelChoice() {
        guard case .choosing = phase else { return }
        autoStart?.cancel()
        phase = .idle
        removeNotifications([Self.choiceNotificationID])
        endBackgroundTime()
        EventLog.log("choice cancelled")
    }

    private func begin(reason: String) {
        guard phase != .sitting else { return }
        autoStart?.cancel()
        removeNotifications([Self.choiceNotificationID])
        countAtStart = store.todayCount
        timer.start(minutes: minutes)
        phase = .sitting
        EventLog.log("sitting started: \(minutes) min (\(reason))")
        if isForeground {
            Chime.playStart()
        } else {
            postNow(id: Self.startNotificationID, title: "Sitting \(minutes) min", body: "Started.",
                    sound: Chime.startSoundFile)
        }
        if let end = timer.endDate {
            MeditationLiveActivity.start(end: end, todayCount: store.todayCount)
            if UserDefaults.standard.bool(forKey: MeditationTimer.ringClockKey) {
                ring?.startMeditationClock(until: end)
            }
        }
        endBackgroundTime()
    }

    // MARK: - Ending

    /// Ends early (End button, ring gesture). Keeps the whole minutes sat.
    func stop(reason: String) {
        guard phase == .sitting else { return }
        let sat = timer.elapsedMinutes()
        store.addMeditation(minutes: sat)
        timer.stop()
        phase = .idle
        MeditationLiveActivity.stop()
        ring?.stopMeditationClock()
        EventLog.log("sitting stopped after \(sat) min (\(reason))")
    }

    /// Finishes when the time is up; called every second on screen, on ring events and when
    /// the app comes back. The end notification already rang if the app was asleep.
    func finishIfDue() {
        guard phase == .sitting, timer.isFinished, let end = timer.endDate else { return }
        let late = Date().timeIntervalSince(end) > Self.lateFinish
        store.addMeditation(minutes: Int(timer.duration / 60))
        timer.stop(cancelNotification: false)
        phase = .idle
        MeditationLiveActivity.stop()
        ring?.stopMeditationClock()
        if isForeground && !late { Chime.playEnd() }
        EventLog.log("sitting finished: \(Int(timer.duration / 60)) min\(late ? " (noticed late)" : "")")
    }

    /// Back in the foreground: catch up a finish, and show the lock-screen countdown that
    /// could not be started from the background.
    func appBecameActive() {
        finishIfDue()
        if phase == .sitting, let end = timer.endDate {
            MeditationLiveActivity.start(end: end, todayCount: store.todayCount)
        }
    }

    // MARK: - Notifications and background time

    private func postChoiceNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Meditation"
        content.body = "\(minutes) min starts in 10 s. Press and hold this to choose another time."
        content.sound = .default
        content.categoryIdentifier = Self.category
        content.interruptionLevel = .timeSensitive
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: Self.choiceNotificationID, content: content, trigger: nil))
    }

    private func postNow(id: String, title: String, body: String, sound: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = UNNotificationSound(named: UNNotificationSoundName(sound))
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    private func removeNotifications(_ ids: [String]) {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: ids)
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Keeps the app running through the 10 s countdown when the phone is locked.
    private func holdBackgroundTime() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "meditation choice") { [weak self] in
            self?.endBackgroundTime()
        }
    }

    private func endBackgroundTime() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}

extension MeditationSession: UNUserNotificationCenterDelegate {
    /// Duration buttons on the lock-screen notification.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async {
            let id = response.actionIdentifier
            if id.hasPrefix("min-"), let minutes = Int(id.dropFirst(4)) {
                if case .choosing = self.phase { self.choose(minutes) }
            } else if id == "cancel" {
                self.cancelChoice()
            }
            completionHandler()
        }
    }

    /// In the foreground the app plays its own sounds and shows the picker itself.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler:
                                    @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(notification.request.identifier.hasPrefix("meditation") ? [] : [.banner, .sound])
    }
}
