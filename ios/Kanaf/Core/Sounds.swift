import AVFoundation
import SwiftUI

/// Kanaf's few short sounds, made for Kanaf from plain tones (no music). Played with each haptic that matters.
/// "Ambient": the silent switch mutes them, and they mix with whatever else is playing instead of stopping it.
/// Off in Settings with «الأصوات».
enum Sounds {
    enum Sound: String { case tap, chime, done, warning, error }

    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "sounds") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "sounds") }
    }

    private static var players: [Sound: AVAudioPlayer] = {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        var found: [Sound: AVAudioPlayer] = [:]
        for sound in [Sound.tap, .chime, .done, .warning, .error] {
            if let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav"),
               let player = try? AVAudioPlayer(contentsOf: url) {
                player.volume = sound == .tap ? 0.5 : 0.8
                player.prepareToPlay()
                found[sound] = player
            }
        }
        return found
    }()

    static func play(_ sound: Sound) {
        guard on, !UIAccessibility.isVoiceOverRunning || sound != .tap, let player = players[sound] else { return }
        player.currentTime = 0
        player.play()
    }

    /// The sound that goes with a haptic.
    static func play(for feedback: SensoryFeedback) {
        switch feedback {
        case .success: play(.chime)
        case .warning: play(.warning)
        case .error: play(.error)
        case .selection: play(.tap)
        default: play(.tap)          // impacts
        }
    }
}
