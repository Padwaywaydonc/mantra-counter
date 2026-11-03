import SwiftUI
import UIKit

/// Opened by holding the counter or by three quick ring taps.
/// For 10 seconds a duration can be tapped; otherwise the last one starts by itself.
/// While sitting an ensō closes, and the countdown also shows on the lock screen.
struct MeditationView: View {
    static let choiceWindow: TimeInterval = 10
    /// A finish noticed later than this (app was in the background) gets no bell:
    /// the notification already rang.
    private static let lateChime: TimeInterval = 5

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager
    @StateObject private var timer = MeditationTimer()
    @AppStorage(MeditationTimer.minutesKey) private var minutes = 10
    @AppStorage(MeditationTimer.ringClockKey) private var ringClock = false
    @State private var countAtStart = 0
    @State private var choiceDeadline = Date().addingTimeInterval(MeditationView.choiceWindow)
    @State private var announcedEnd = false
    @State private var recorded = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if timer.isRunning {
                running
            } else {
                picker
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { choiceDeadline = Date().addingTimeInterval(Self.choiceWindow) }
        .onChange(of: ring.tripleTaps) {
            // Triple tap on the ring: begin right away from the picker, end while sitting.
            if timer.isRunning {
                finish()
            } else {
                begin()
            }
        }
        .onDisappear { finish(dismissing: false) }
    }

    private var picker: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let secondsLeft = max(0, Int(choiceDeadline.timeIntervalSince(context.date).rounded(.up)))
            VStack(spacing: 36) {
                Text("Meditation").font(Theme.zen(34, weight: .light)).foregroundStyle(Theme.ink)
                HStack(spacing: 10) {
                    ForEach(MeditationTimer.choices, id: \.self) { choice in
                        Button {
                            minutes = choice
                            begin()
                        } label: {
                            Text("\(choice)")
                                .font(Theme.zen(20, weight: .light))
                                .frame(width: 46, height: 46)
                                .overlay(Circle().stroke(choice == minutes ? Theme.accent : Theme.faint))
                        }
                        .foregroundStyle(choice == minutes ? Theme.ink : Theme.dim)
                        .accessibilityLabel("\(choice) minutes")
                    }
                }
                Text("minutes").font(Theme.zen(15, weight: .light)).foregroundStyle(Theme.dim)
                Text("tap a time, or \(minutes) min starts in \(secondsLeft) s")
                    .font(Theme.zen(15, weight: .light))
                    .foregroundStyle(Theme.dim)
                    .monospacedDigit()
                Button("Close") { dismiss() }
                    .font(Theme.zen(15, weight: .light))
                    .foregroundStyle(Theme.dim)
            }
            .onChange(of: secondsLeft) { _, left in
                if left == 0 && !timer.isRunning { begin() }
            }
        }
    }

    private var running: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(spacing: 48) {
                ZStack {
                    Circle().stroke(Theme.faint, lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: timer.progress())
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: timer.progress())
                    VStack(spacing: 6) {
                        Text(MeditationTimer.format(timer.remaining()))
                            .font(Theme.zen(64))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                        Text("time left")
                            .font(Theme.zen(13, weight: .light))
                            .foregroundStyle(Theme.dim)
                    }
                }
                .frame(width: 260, height: 260)

                HStack(spacing: 48) {
                    stat(max(0, store.todayCount - countAtStart), "this session")
                    stat(store.todayCount, "today")
                }

                Button(timer.isFinished ? "Done" : "End") { finish() }
                    .font(Theme.zen(20, weight: .light))
                    .foregroundStyle(Theme.dim)
            }
            .onChange(of: timer.isFinished) { _, finished in
                guard finished, !announcedEnd else { return }
                announcedEnd = true
                recordMinutes()
                MeditationLiveActivity.stop()
                ring.stopMeditationClock()
                let late = timer.endDate.map { Date().timeIntervalSince($0) > Self.lateChime } ?? false
                if !late { Chime.play() }
            }
        }
    }

    private func begin() {
        guard !timer.isRunning else { return }
        announcedEnd = false
        recorded = false
        countAtStart = store.todayCount
        timer.start(minutes: minutes)
        if let end = timer.endDate {
            MeditationLiveActivity.start(end: end, todayCount: store.todayCount)
            if ringClock { ring.startMeditationClock(until: end) }
        }
    }

    /// Ends the sitting (early or after the bell), keeps its minutes, and closes the screen.
    private func finish(dismissing: Bool = true) {
        recordMinutes()
        timer.stop()
        MeditationLiveActivity.stop()
        ring.stopMeditationClock()
        if dismissing { dismiss() }
    }

    private func recordMinutes() {
        guard !recorded, timer.isRunning else { return }
        recorded = true
        store.addMeditation(minutes: timer.elapsedMinutes())
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(Theme.zen(30, weight: .light)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(Theme.zen(13, weight: .light)).foregroundStyle(Theme.dim)
        }
    }
}
