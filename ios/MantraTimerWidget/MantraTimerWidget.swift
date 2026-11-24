import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MantraTimerWidgetBundle: WidgetBundle {
    var body: some Widget {
        MeditationActivityWidget()
        ProstrationActivityWidget()
        if #available(iOS 18.0, *) {
            StartMeditationControl()
        }
    }
}

/// A button for the lock screen (instead of the torch or camera) or Control Center.
@available(iOS 18.0, *)
struct StartMeditationControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.padway.mantraring.start-meditation") {
            ControlWidgetButton(action: StartMeditationIntent()) {
                Label("Meditate", systemImage: "figure.mind.and.body")
            }
        }
        .displayName("Start meditation")
        .description("Opens the choice of how long to sit.")
    }
}

/// Lock screen and Dynamic Island countdown, like Apple's own timer.
struct MeditationActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MeditationAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: "figure.mind.and.body")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sitting").font(.system(.headline, design: .serif))
                    Text("\(context.state.mantras) mantras")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                countdown(context, size: 40)
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Sitting", systemImage: "figure.mind.and.body")
                        .font(.system(.subheadline, design: .serif))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.mantras) mantras").font(.system(.subheadline, design: .serif))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    countdown(context, size: 34)
                }
            } compactLeading: {
                Image(systemName: "figure.mind.and.body")
            } compactTrailing: {
                Text(timerInterval: context.attributes.start...context.state.end, countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "figure.mind.and.body")
            }
        }
    }

    private func countdown(_ context: ActivityViewContext<MeditationAttributes>, size: CGFloat) -> some View {
        Text(timerInterval: context.attributes.start...context.state.end, countsDown: true)
            .font(.system(size: size, weight: .light, design: .serif))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}

/// Lock screen and Dynamic Island progress while prostrating.
struct ProstrationActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ProstrationAttributes.self) { context in
            HStack(spacing: 14) {
                silhouette(height: 18)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Prostrations").font(.system(.headline, design: .serif))
                    ProgressView(value: Double(min(context.state.count, context.attributes.goal)),
                                 total: Double(context.attributes.goal))
                        .tint(.white)
                }
                Spacer()
                progressText(context, size: 30)
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { silhouette(height: 16) }
                DynamicIslandExpandedRegion(.trailing) { progressText(context, size: 22) }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: Double(min(context.state.count, context.attributes.goal)),
                                 total: Double(context.attributes.goal))
                        .tint(.white)
                }
            } compactLeading: {
                silhouette(height: 10)
            } compactTrailing: {
                Text("\(context.state.count)").monospacedDigit()
            } minimal: {
                Text("\(context.state.count)").monospacedDigit()
            }
        }
    }

    private func progressText(_ context: ActivityViewContext<ProstrationAttributes>, size: CGFloat) -> some View {
        Text("\(context.state.count) / \(context.attributes.goal)")
            .font(.system(size: size, weight: .light, design: .serif))
            .monospacedDigit()
    }

    @ViewBuilder
    private func silhouette(height: CGFloat) -> some View {
        if let image = UIImage(named: "prostration") {
            Image(uiImage: image).renderingMode(.template).resizable().scaledToFit().frame(height: height)
        }
    }
}
