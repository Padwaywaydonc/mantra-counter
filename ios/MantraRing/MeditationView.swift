import SwiftUI
import UIKit

/// Opened by pressing and holding the counter screen.
/// Pick a duration, then an ensō closes as the time passes.
struct MeditationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var ring: RingManager
    /// Started by a triple tap on the ring: skip the picker and begin right away.
    var autoStart = false
    @State private var countAtStart = 0
    @StateObject private var timer = MeditationTimer()
    @AppStorage(MeditationTimer.minutesKey) private var minutes = 10
    @State private var announcedEnd = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if timer.isRunning {
                running
            } else {
                picker
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { if autoStart { begin() } }
        .onChange(of: ring.tripleTaps) {
            // Triple tap on the ring: begin from the picker, end while running.
            if timer.isRunning {
                timer.stop()
                dismiss()
            } else {
                begin()
            }
        }
        .onDisappear { timer.stop() }
    }

    private var picker: some View {
        VStack(spacing: 40) {
            Text("Meditation").font(Theme.zen(34, weight: .light)).foregroundStyle(Theme.ink)
            HStack(spacing: 14) {
                ForEach(MeditationTimer.choices, id: \.self) { choice in
                    Button { minutes = choice } label: {
                        Text("\(choice)")
                            .font(Theme.zen(22, weight: .light))
                            .frame(width: 52, height: 52)
                            .overlay(Circle().stroke(choice == minutes ? Theme.ink : Theme.faint))
                    }
                    .foregroundStyle(choice == minutes ? Theme.ink : Theme.dim)
                }
            }
            Text("minutes").font(Theme.zen(15, weight: .light)).foregroundStyle(Theme.dim)
            Button("Begin", action: begin)
            .font(Theme.zen(22, weight: .light))
            .foregroundStyle(Theme.ink)
            Button("Close") { dismiss() }
                .font(Theme.zen(15, weight: .light))
                .foregroundStyle(Theme.dim)
        }
    }

    private var running: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(spacing: 48) {
                ZStack {
                    Circle().stroke(Theme.faint, lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: timer.progress())
                        .stroke(Theme.ink, style: StrokeStyle(lineWidth: 6, lineCap: .round))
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

                Button(timer.isFinished ? "Done" : "End") {
                    timer.stop()
                    dismiss()
                }
                .font(Theme.zen(20, weight: .light))
                .foregroundStyle(Theme.dim)
            }
            .onChange(of: timer.isFinished) { _, finished in
                guard finished, !announcedEnd else { return }
                announcedEnd = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }

    private func begin() {
        announcedEnd = false
        countAtStart = store.todayCount
        timer.start(minutes: minutes)
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(Theme.zen(30, weight: .light)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(Theme.zen(13, weight: .light)).foregroundStyle(Theme.dim)
        }
    }
}
