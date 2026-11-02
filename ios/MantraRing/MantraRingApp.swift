import SwiftUI
import UIKit

@main
struct MantraRingApp: App {
    static let thresholdKey = "tapThreshold"

    @StateObject private var store: CounterStore
    @StateObject private var ring: RingManager

    init() {
        let store = CounterStore()
        let saved = UserDefaults.standard.double(forKey: Self.thresholdKey)
        let threshold = saved > 0 ? saved : TapDetector.defaultThreshold
        let haptic = UIImpactFeedbackGenerator(style: .light)
        _store = StateObject(wrappedValue: store)
        _ring = StateObject(wrappedValue: RingManager(threshold: threshold) {
            store.increment()
            haptic.impactOccurred()
        })
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                CounterView()
            }
            .environmentObject(store)
            .environmentObject(ring)
            .preferredColorScheme(.dark)
        }
    }
}
