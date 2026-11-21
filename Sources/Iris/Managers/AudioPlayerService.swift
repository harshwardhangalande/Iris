import Foundation
import AVFoundation
import AppKit

public final class AudioPlayerService {
    public static let shared = AudioPlayerService()

    private var player: AVAudioPlayer?

    private init() {}

    public func playSound(named name: String, volume: Double = 0.8) {
        guard AppSettings.shared.soundEnabled else { return }

        // Try Bundle.module first, then Bundle.main, then relative resources directory
        var soundURL: URL? = Bundle.module.url(forResource: name, withExtension: "mp3", subdirectory: "Resources/Sounds")
        if soundURL == nil {
            soundURL = Bundle.module.url(forResource: name, withExtension: "m4a", subdirectory: "Resources/Sounds")
        }
        if soundURL == nil {
            soundURL = Bundle.main.url(forResource: name, withExtension: "mp3")
        }
        if soundURL == nil {
            soundURL = Bundle.main.url(forResource: name, withExtension: "m4a")
        }

        // Fallback search in working folder if running via swift run
        if soundURL == nil {
            let directPath = "Sources/Iris/Resources/Sounds/\(name).mp3"
            if FileManager.default.fileExists(atPath: directPath) {
                soundURL = URL(fileURLWithPath: directPath)
            } else {
                let m4aPath = "Sources/Iris/Resources/Sounds/\(name).m4a"
                if FileManager.default.fileExists(atPath: m4aPath) {
                    soundURL = URL(fileURLWithPath: m4aPath)
                }
            }
        }

        guard let url = soundURL else {
            // Fallback system beep/chime
            NSSound.beep()
            return
        }

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = Float(volume)
            player?.prepareToPlay()
            player?.play()
        } catch {
            print("AudioPlayerService error playing \(name): \(error)")
        }
    }

    public func playBreakStart(theme: String) {
        let soundName = "\(theme)-start"
        playSound(named: soundName, volume: AppSettings.shared.soundVolume)
    }

    public func playBreakEnd(theme: String) {
        let soundName = "\(theme)-end"
        playSound(named: soundName, volume: AppSettings.shared.soundVolume)
    }

    public func playBlinkReminder() {
        playSound(named: "reminder-blink", volume: AppSettings.shared.soundVolume)
    }

    public func playPostureReminder() {
        playSound(named: "reminder-posture", volume: AppSettings.shared.soundVolume)
    }

    public func playTick() {
        playSound(named: "reminder-ticked", volume: AppSettings.shared.soundVolume * 0.4)
    }
}
