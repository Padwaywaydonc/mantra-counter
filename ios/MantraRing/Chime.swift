import AVFoundation
import UIKit

/// Start and end signals for a meditation: a singing-bowl bell and soft vibrations.
enum Chime {
    static let vibrations = 3
    static let vibrationGap: TimeInterval = 0.9

    private static var player: AVAudioPlayer?

    static let startSoundFile = "bell.wav"
    static let endSoundFile = "bell.wav"

    static func playStart() {
        play(startSoundFile)
        vibrate(times: 1)
    }

    static func playEnd() {
        play(endSoundFile)
        vibrate(times: vibrations)
    }

    private static func vibrate(times: Int) {
        let haptic = UIImpactFeedbackGenerator(style: .soft)
        haptic.prepare()
        for i in 0..<times {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * vibrationGap) {
                haptic.impactOccurred(intensity: 0.7)
            }
        }
    }

    /// Ambient: mixes with other audio and respects the silent switch (then only vibration).
    private static func play(_ file: String) {
        let name = (file as NSString).deletingPathExtension
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
        } catch {
            player = nil
        }
    }
}
