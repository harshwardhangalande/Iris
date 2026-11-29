import Foundation

/// Coordinates short (<1s), non-verbal companion animal cues strictly at key moments:
/// break start, break complete, streak milestone/goal hit, and tap-to-pet (plus Settings preview).
/// Never fires on every routine popup, respects system mute, Smart Pause, video mute, and settings toggles.
public final class MascotAudioCuePlayer {
    public static let shared = MascotAudioCuePlayer()

    public enum CueEvent: Equatable {
        case breakStart
        case breakComplete
        case streakMilestone
        case tapPet
        case settingsPreview
    }

    private init() {}

    public func soundAssetName(for character: MascotCharacter) -> String {
        "mascot-\(character.rawValue)-cue"
    }

    public func shouldPlayCue(
        event: CueEvent,
        companionEnabled: Bool = AppSettings.shared.companionEnabled,
        soundEnabled: Bool = AppSettings.shared.soundEnabled,
        tactileDelightsEnabled: Bool = AppSettings.shared.tactileSoundDelightsEnabled,
        mascotSoundsEnabled: Bool = AppSettings.shared.mascotSoundsEnabled,
        isSystemMuted: Bool = AudioHALHelper.getSystemOutputMute(),
        isMeetingActive: Bool = MeetingDetector.shared.isMeetingOrRecordingActive,
        autoMuteVideo: Bool = AppSettings.shared.autoMuteSoundWhenVideoPlaying,
        isVideoPlaying: Bool = VideoPlaybackDetector.shared.isVideoPlayingOnScreen()
    ) -> Bool {
        if !companionEnabled { return false }
        if isSystemMuted { return false }
        if isMeetingActive && event != .settingsPreview { return false }

        if event == .settingsPreview {
            return mascotSoundsEnabled
        }

        guard soundEnabled, tactileDelightsEnabled, mascotSoundsEnabled else {
            return false
        }
        if autoMuteVideo && isVideoPlaying {
            return false
        }
        return true
    }

    public func playIfAllowed(
        event: CueEvent,
        character: MascotCharacter = AppSettings.shared.activeMascot,
        delay: TimeInterval = 0.0
    ) {
        guard shouldPlayCue(event: event) else { return }

        let assetName = soundAssetName(for: character)
        let scaledVolume: Double
        switch event {
        case .breakStart:
            scaledVolume = AppSettings.shared.soundVolume * 0.36
        case .breakComplete, .streakMilestone:
            scaledVolume = AppSettings.shared.soundVolume * 0.48
        case .tapPet:
            scaledVolume = AppSettings.shared.soundVolume * 0.44
        case .settingsPreview:
            scaledVolume = max(0.35, AppSettings.shared.soundVolume * 0.52)
        }

        if delay > 0.01 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                guard self.shouldPlayCue(event: event) else { return }
                AudioPlayerService.shared.playOptionalSound(named: assetName, volume: scaledVolume)
            }
        } else {
            AudioPlayerService.shared.playOptionalSound(named: assetName, volume: scaledVolume)
        }
    }
}
