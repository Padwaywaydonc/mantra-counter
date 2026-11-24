import AppIntents

/// Starts meditation from the lock screen or Control Center, like three taps on the ring:
/// the 10 s choice opens and the last duration starts unless another is picked.
/// As a Live Activity intent it runs inside the app, which may then show the countdown
/// on the lock screen even though the phone stays locked.
struct StartMeditationIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start meditation"
    static let description = IntentDescription("Opens the choice of how long to sit; the last time starts after 10 s.")

    init() {}

    func perform() async throws -> some IntentResult {
        await MeditationStarter.start()
        return .result()
    }
}

/// The app registers how to start a sitting; the widget extension only shows the button.
enum MeditationStarter {
    @MainActor static var handler: (() async -> Void)?

    @MainActor static func start() async {
        await handler?()
    }
}
