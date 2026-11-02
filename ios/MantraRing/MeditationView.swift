import SwiftUI
import UIKit

/// Opened by pressing and holding the counter screen.
/// Pick a duration, then an ensō closes as the time passes.
struct MeditationView: View {
    @Environment(\.dismiss) private var dismiss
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
            Button("Begin") {
                announcedEnd = false
                timer.start(minutes: minutes)
            }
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
                    Text(MeditationTimer.format(timer.remaining()))
                        .font(Theme.zen(64))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: 260, height: 260)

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
}
