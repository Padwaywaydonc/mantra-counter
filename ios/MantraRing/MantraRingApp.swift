import SwiftUI
import UIKit

@main
struct MantraRingApp: App {
    static let thresholdKey = "tapThreshold"
    static let sourceKey = "countingSource"

    @StateObject private var store: CounterStore
    @StateObject private var ring: RingManager
    @Environment(\.scenePhase) private var scenePhase
    /// Changing the palette rebuilds the views so every screen picks up the new colours.
    @AppStorage(Palette.key) private var palette = Palette.current

    init() {
        let store = CounterStore()
        // CI screenshots: show a count part-way through the third mala.
        if CommandLine.arguments.contains("-screenshotDemo"), store.todayCount == 0 {
            (0..<230).forEach { _ in store.increment() }
            (0..<12).forEach { _ in store.addProstration() }
            store.addMeditation(minutes: 25)
        }
        let saved = UserDefaults.standard.double(forKey: Self.thresholdKey)
        let threshold = saved > 0 ? saved : TapDetector.defaultThreshold
        let haptic = UIImpactFeedbackGenerator(style: .light)
        _store = StateObject(wrappedValue: store)
        let source = UserDefaults.standard.string(forKey: Self.sourceKey)
            .flatMap(RingManager.Source.init(rawValue:)) ?? .ring
        _ring = StateObject(wrappedValue: RingManager(source: source, threshold: threshold, onTap: {
            store.increment()
            haptic.impactOccurred()
            MeditationLiveActivity.update(todayCount: store.todayCount)
        }, onTripleTap: {
            store.remove(TripleTapDetector.taps)
            MeditationLiveActivity.update(todayCount: store.todayCount)
        }, onProstration: {
            store.addProstration()
            haptic.impactOccurred()
            ProstrationLiveActivity.counted(store.todayProstrations)
        }))
        ProstrationSchedule.load().scheduleReminder()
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
            .preferredColorScheme(.dark)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { ring.refreshProstrations() }
                ProstrationLiveActivity.endIfIdle()
            }
            .onAppear { ring.onMotionTick = { ProstrationLiveActivity.endIfIdle() } }
        }
    }
}
