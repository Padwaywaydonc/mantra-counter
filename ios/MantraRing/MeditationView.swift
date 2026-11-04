import SwiftUI

/// The meditation screen: the 10 s duration choice, then an ensō that closes as time passes.
/// All logic lives in MeditationSession, so it also runs with the phone locked.
struct MeditationView: View {
    @EnvironmentObject private var store: CounterStore
    @EnvironmentObject private var session: MeditationSession

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch session.phase {
            case .choosing(let deadline): picker(deadline)
            case .sitting: running
            case .idle: EmptyView()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func picker(_ deadline: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let secondsLeft = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
            VStack(spacing: 36) {
                Text("Meditation").font(Theme.zen(34, weight: .light)).foregroundStyle(Theme.ink)
                HStack(spacing: 10) {
                    ForEach(MeditationTimer.choices, id: \.self) { choice in
                        Button { session.choose(choice) } label: {
                            Text("\(choice)")
                                .font(Theme.zen(20, weight: .light))
                                .frame(width: 46, height: 46)
                                .overlay(Circle().stroke(choice == session.minutes ? Theme.accent : Theme.faint))
                        }
                        .foregroundStyle(choice == session.minutes ? Theme.ink : Theme.dim)
                        .accessibilityLabel("\(choice) minutes")
                    }
                }
                Text("minutes").font(Theme.zen(15, weight: .light)).foregroundStyle(Theme.dim)
                Text("tap a time, or \(session.minutes) min starts in \(secondsLeft) s")
                    .font(Theme.zen(15, weight: .light))
                    .foregroundStyle(Theme.dim)
                    .monospacedDigit()
                Button("Close") { session.cancelChoice() }
                    .font(Theme.zen(15, weight: .light))
                    .foregroundStyle(Theme.dim)
            }
        }
    }

    private var running: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let timer = session.timer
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
                    stat(max(0, store.todayCount - session.countAtStart), "this session")
                    stat(store.todayCount, "today")
                }

                Button("End") { session.stop(reason: "End button") }
                    .font(Theme.zen(20, weight: .light))
                    .foregroundStyle(Theme.dim)
            }
            .onChange(of: context.date) { session.finishIfDue() }
        }
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(Theme.zen(30, weight: .light)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(Theme.zen(13, weight: .light)).foregroundStyle(Theme.dim)
        }
    }
}
