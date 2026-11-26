import Foundation
import AVFoundation
import AppKit

public enum SoundTheme: String, CaseIterable, Identifiable {
    case bell = "bell"
    case bubbles = "bubbles"
    case coin = "coin"
    case flute = "flute"
    case harp = "harp"
    case original = "original"
    case piano = "piano"
    case twinkle = "twinkle"
    case v2 = "v2"
    case whoosh = "whoosh"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .bell: return "Gentle Bell"
        case .bubbles: return "Soft Bubbles"
        case .coin: return "Chime Coin"
        case .flute: return "Zen Flute"
        case .harp: return "Harp Caress"
        case .original: return "Classic Original"
        case .piano: return "Peaceful Piano"
        case .twinkle: return "Starlight Twinkle"
        case .v2: return "Modern Iris v2"
        case .whoosh: return "Subtle Whoosh"
        }
    }
}

public final class AudioPlayerService: NSObject, AVAudioPlayerDelegate {
    public static let shared = AudioPlayerService()

    private var activePlayers = [AVAudioPlayer]()
    private let playerLock = NSLock()

    override private init() {
        super.init()
    }

    private func findSoundURL(named name: String) -> URL? {
        // Security sanitization: strip any directory traversal characters
        let safeName = name.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "", options: .regularExpression)
        guard !safeName.isEmpty else { return nil }

        // 1. Check inside App Bundle Resources
        if let resourceURL = Bundle.main.resourceURL {
            let candidates = [
                resourceURL.appendingPathComponent("Sounds").appendingPathComponent("\(safeName).mp3"),
                resourceURL.appendingPathComponent("Sounds").appendingPathComponent("\(safeName).m4a"),
                resourceURL.appendingPathComponent("\(safeName).mp3"),
                resourceURL.appendingPathComponent("\(safeName).m4a"),
                resourceURL.appendingPathComponent("Iris_Iris.bundle").appendingPathComponent("Contents/Resources/Resources/Sounds/\(safeName).mp3"),
                resourceURL.appendingPathComponent("Iris_Iris.bundle").appendingPathComponent("Contents/Resources/Resources/Sounds/\(safeName).m4a")
            ]

            for candidate in candidates {
                if FileManager.default.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
        }

        // 2. Check SPM Bundle.module (active during `swift test` and `swift run`)
        for ext in ["m4a", "mp3"] {
            if let url = Bundle.module.url(forResource: safeName, withExtension: ext, subdirectory: "Resources/Sounds") {
                return url
            }
            if let url = Bundle.module.url(forResource: safeName, withExtension: ext, subdirectory: "Sounds") {
                return url
            }
        }

        #if DEBUG
        // 2. Relative paths only in Debug / 'swift run' development builds
        let relativeCandidates = [
            "Resources/Sounds/\(safeName).mp3",
            "Resources/Sounds/\(safeName).m4a",
            "Sources/Iris/Resources/Sounds/\(safeName).mp3",
            "Sources/Iris/Resources/Sounds/\(safeName).m4a"
        ]

        for path in relativeCandidates {
            let fullURL = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: fullURL.path) {
                return fullURL
            }
        }
        #endif

        return nil
    }

    public func playSound(named name: String, volume: Double = 0.8, playbackRate: Float = 1.0, force: Bool = false) {
        guard force || AppSettings.shared.soundEnabled else { return }

        // Auto-mute sound if video is playing on screen
        if !force && AppSettings.shared.autoMuteSoundWhenVideoPlaying && VideoPlaybackDetector.shared.isVideoPlayingOnScreen() {
            print("AudioPlayerService: Auto-muted sound '\(name)' because video is actively playing on screen (\(VideoPlaybackDetector.shared.activeVideoAppName ?? "Video")).")
            return
        }

        guard let url = findSoundURL(named: name) else {
            print("AudioPlayerService: sound not found for '\(name)', playing system beep.")
            NSSound.beep()
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = Float(max(0.0, min(1.0, volume)))
            if abs(playbackRate - 1.0) > 0.01 {
                player.enableRate = true
                player.rate = max(0.5, min(2.0, playbackRate))
            }
            player.prepareToPlay()

            playerLock.lock()
            activePlayers.append(player)
            playerLock.unlock()

            if !player.play() {
                playerLock.lock()
                activePlayers.removeAll(where: { $0 === player })
                playerLock.unlock()
            }
        } catch {
            print("AudioPlayerService error playing \(name): \(error)")
            NSSound.beep()
        }
    }

    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playerLock.lock()
        activePlayers.removeAll(where: { $0 === player })
        playerLock.unlock()
    }

    public func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        playerLock.lock()
        activePlayers.removeAll(where: { $0 === player })
        playerLock.unlock()
    }

    public func playBreakStart(theme: String, force: Bool = false) {
        guard force || AppSettings.shared.playStartSound else { return }
        let validTheme = SoundTheme(rawValue: theme.lowercased())?.rawValue ?? "bell"
        let soundName: String
        if validTheme == "coin" {
            soundName = "coin-prefix"
        } else if validTheme == "v2" {
            soundName = "v2-break-start"
        } else {
            soundName = "\(validTheme)-start"
        }
        playSound(named: soundName, volume: AppSettings.shared.soundVolume, force: force)
    }

    public func playBreakEnd(theme: String, force: Bool = false) {
        guard force || AppSettings.shared.playEndSound else { return }
        let validTheme = SoundTheme(rawValue: theme.lowercased())?.rawValue ?? "bell"
        let soundName: String
        if validTheme == "coin" {
            soundName = "coin-suffix"
        } else if validTheme == "v2" {
            soundName = "v2-break-end"
        } else {
            soundName = "\(validTheme)-end"
        }
        playSound(named: soundName, volume: AppSettings.shared.soundVolume, force: force)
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

    public func playPlayfulCelebration() {
        guard AppSettings.shared.soundEnabled && AppSettings.shared.playfulSoundsEnabled else { return }
        if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        if VideoPlaybackDetector.shared.isVideoPlayingOnScreen() && AppSettings.shared.autoMuteSoundWhenVideoPlaying { return }
        playSound(named: "coin-suffix", volume: AppSettings.shared.soundVolume, force: true)
    }

    public func playTactilePop() {
        guard AppSettings.shared.tactileSoundDelightsEnabled && AppSettings.shared.soundEnabled else { return }
        if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        if VideoPlaybackDetector.shared.isVideoPlayingOnScreen() && AppSettings.shared.autoMuteSoundWhenVideoPlaying { return }
        playSound(named: "reminder-custom-touch", volume: AppSettings.shared.soundVolume * 0.55, force: true)
    }

    public func playTinyWinChime(step: Int = 1) {
        guard AppSettings.shared.tactileSoundDelightsEnabled && AppSettings.shared.soundEnabled else { return }
        if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        if VideoPlaybackDetector.shared.isVideoPlayingOnScreen() && AppSettings.shared.autoMuteSoundWhenVideoPlaying { return }
        // Subtle ascending pentatonic progression across sequential habits or constellation nodes
        let rates: [Float] = [1.0, 1.08, 1.16, 1.26, 1.38]
        let clampedIdx = max(0, min(rates.count - 1, step - 1))
        playSound(named: "reminder-custom-glow", volume: AppSettings.shared.soundVolume * 0.55, playbackRate: rates[clampedIdx], force: true)
    }

    public func playShieldSaved() {
        guard AppSettings.shared.soundEnabled else { return }
        if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        playSound(named: "reminder-custom-chime", volume: AppSettings.shared.soundVolume * 0.65, force: true)
    }

    /// Plays a bundled optional audio cue quietly without falling back to `NSSound.beep()`.
    public func playOptionalSound(named name: String, volume: Double = 0.5, playbackRate: Float = 1.0) {
        guard !AudioHALHelper.getSystemOutputMute() else { return }
        guard let url = findSoundURL(named: name) else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = Float(max(0.0, min(1.0, volume)))
            if abs(playbackRate - 1.0) > 0.01 {
                player.enableRate = true
                player.rate = max(0.5, min(2.0, playbackRate))
            }
            player.prepareToPlay()

            playerLock.lock()
            activePlayers.append(player)
            playerLock.unlock()

            if !player.play() {
                playerLock.lock()
                activePlayers.removeAll(where: { $0 === player })
                playerLock.unlock()
            }
        } catch {
            // Do not beep or interrupt the user if an optional cue fails to decode
        }
    }
}
