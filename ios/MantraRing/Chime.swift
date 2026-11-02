import AVFoundation
import UIKit

/// The end-of-meditation signal: a singing-bowl bell and three soft vibrations.
enum Chime {
    static let soundFile = "bell.wav"
    static let vibrations = 3
    static let vibrationGap: TimeInterval = 0.9

    private static var player: AVAudioPlayer?

    static func play() {
        playBell()
        let haptic = UIImpactFeedbackGenerator(style: .soft)
        haptic.prepare()
        for i in 0..<vibrations {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * vibrationGap) {
                haptic.impactOccurred(intensity: 0.7)
            }
        }
    }

    /// Ambient: mixes with other audio and respects the silent switch (then only the vibrations).
    private static func playBell() {
        guard let url = Bundle.main.url(forResource: "bell", withExtension: "wav") else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
        } catch {
            player = nil
        }
    }
}
