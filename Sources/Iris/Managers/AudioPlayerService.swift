import Foundation
import AVFoundation
import AppKit

public final class AudioPlayerService {
    public static let shared = AudioPlayerService()

    private var player: AVAudioPlayer?

    private init() {}

    private func findSoundURL(named name: String) -> URL? {
        // 1. Check inside App Bundle Resources
        if let resourceURL = Bundle.main.resourceURL {
            // Check Resources/Sounds/
            let mp3InSounds = resourceURL.appendingPathComponent("Sounds").appendingPathComponent("\(name).mp3")
            if FileManager.default.fileExists(atPath: mp3InSounds.path) { return mp3InSounds }

            let m4aInSounds = resourceURL.appendingPathComponent("Sounds").appendingPathComponent("\(name).m4a")
            if FileManager.default.fileExists(atPath: m4aInSounds.path) { return m4aInSounds }

            // Check direct in Resources/
            let directMp3 = resourceURL.appendingPathComponent("\(name).mp3")
            if FileManager.default.fileExists(atPath: directMp3.path) { return directMp3 }

            let directM4a = resourceURL.appendingPathComponent("\(name).m4a")
            if FileManager.default.fileExists(atPath: directM4a.path) { return directM4a }

            // Check if nested in SPM Iris_Iris.bundle
            let spmMp3 = resourceURL.appendingPathComponent("Iris_Iris.bundle").appendingPathComponent("Contents/Resources/Resources/Sounds/\(name).mp3")
            if FileManager.default.fileExists(atPath: spmMp3.path) { return spmMp3 }

            let spmM4a = resourceURL.appendingPathComponent("Iris_Iris.bundle").appendingPathComponent("Contents/Resources/Resources/Sounds/\(name).m4a")
            if FileManager.default.fileExists(atPath: spmM4a.path) { return spmM4a }
        }

        // 2. Relative paths when running via 'swift run'
        let relativeCandidates = [
            "Resources/Sounds/\(name).mp3",
            "Resources/Sounds/\(name).m4a",
            "Sources/Iris/Resources/Sounds/\(name).mp3",
            "Sources/Iris/Resources/Sounds/\(name).m4a"
        ]

        for path in relativeCandidates {
            if FileManager.default.fileExists(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }

        return nil
    }

    public func playSound(named name: String, volume: Double = 0.8) {
        guard AppSettings.shared.soundEnabled else { return }

        guard let url = findSoundURL(named: name) else {
            print("AudioPlayerService: sound not found for '\(name)', playing system beep.")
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
            NSSound.beep()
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
