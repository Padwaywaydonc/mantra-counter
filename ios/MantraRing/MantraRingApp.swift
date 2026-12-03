import SwiftUI
import UIKit

@main
struct MantraRingApp: App {
    static let thresholdKey = "tapThreshold"
    static let sourceKey = "countingSource"
    /// CI screenshots: sample counts, a connected-looking ring, no permission prompts.
    static let isScreenshotDemo = CommandLine.arguments.contains("-screenshotDemo")

    @StateObject private var store: CounterStore
    @StateObject private var ring: RingManager
    @StateObject private var session: MeditationSession
    @Environment(\.scenePhase) private var scenePhase
    /// Changing the palette rebuilds the views so every screen picks up the new colours.
    @AppStorage(Palette.key) private var palette = Palette.current

    init() {
        let store = CounterStore()
        // CI screenshots: show a count part-way through the third mala.
        if Self.isScreenshotDemo, store.todayCount == 0 {
            (0..<230).forEach { _ in store.increment() }
            (0..<12).forEach { _ in store.addProstration() }
            store.addMeditation(minutes: 25)
        }
        let saved = UserDefaults.standard.double(forKey: Self.thresholdKey)
        let threshold = saved > 0 ? saved : TapDetector.defaultThreshold
        let haptic = UIImpactFeedbackGenerator(style: .light)
        _store = StateObject(wrappedValue: store)
        let session = MeditationSession(store: store)
        _session = StateObject(wrappedValue: session)
        let source = UserDefaults.standard.string(forKey: Self.sourceKey)
            .flatMap(RingManager.Source.init(rawValue:)) ?? .ring
        let ring = RingManager(source: source, threshold: threshold, onTap: {
            store.increment()
            haptic.impactOccurred()
            MeditationLiveActivity.update(todayCount: store.todayCount)
            session.finishIfDue()
        }, onGesture: { taps in
            store.remove(taps)
            MeditationLiveActivity.update(todayCount: store.todayCount)
            session.ringGesture()
        }, onProstration: {
            // Sitting still with hands moving now and then is not prostrating.
            guard !session.isSitting else {
                EventLog.log("prostration ignored while sitting")
                return
            }
            store.addProstration()
            haptic.impactOccurred()
            ProstrationLiveActivity.counted(store.todayProstrations)
            EventLog.log("prostration counted: \(store.todayProstrations)")
        })
        session.attach(ring)
        MeditationStarter.handler = { [weak session] in await session?.startFromLockScreen() }
        _ring = StateObject(wrappedValue: ring)
        if !Self.isScreenshotDemo { ProstrationSchedule.load().scheduleReminder() }
        ProstrationRecordings.prune()
        EventLog.log("app launched")
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CounterView()
            }
            .id(palette)
            .tint(Theme.dim)
            .environmentObject(store)
            .environmentObject(ring)
            .environmentObject(session)
            .preferredColorScheme(.dark)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    ring.refreshProstrations()
                    session.appBecameActive()
                }
                ProstrationLiveActivity.endIfIdle()
            }
            .onAppear { ring.onMotionTick = { ProstrationLiveActivity.endIfIdle() } }
        }
    }
}
