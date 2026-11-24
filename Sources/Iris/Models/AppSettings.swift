import Foundation
import SwiftUI
import Combine

public enum IrisUIStyle: String, CaseIterable, Identifiable {
    case playful = "playful"
    case classic = "classic"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .playful: return "Playful (Duolingo Style)"
        case .classic: return "Classic (Liquid Glass)"
        }
    }

    public var description: String {
        switch self {
        case .playful:
            return "Chunky 3D buttons, energetic springs, animated Iris mascot, celebrations, and daily streaks."
        case .classic:
            return "Original Iris v1.0.0 aesthetic with refined Liquid Glass materials, subtle glows, and minimalist controls."
        }
    }
}

public enum MascotCharacter: String, CaseIterable, Identifiable {
    case iris = "iris"
    case blinky = "blinky"
    case ollie = "ollie"
    case mochi = "mochi"
    case pixel = "pixel"

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .iris: return "Iris"
        case .blinky: return "Blinky"
        case .ollie: return "Ollie"
        case .mochi: return "Mochi"
        case .pixel: return "Pixel"
        }
    }

    public var title: String {
        switch self {
        case .iris: return "Iris (Cosmic Eye)"
        case .blinky: return "Blinky (Tear Drop)"
        case .ollie: return "Ollie (20/20 Owl)"
        case .mochi: return "Mochi (Zen Pebble)"
        case .pixel: return "Pixel (Retro CRT)"
        }
    }

    public var description: String {
        switch self {
        case .iris:
            return "Curious cosmic eye with responsive pupil, expressive catchlights, and rainbow reflection."
        case .blinky:
            return "Cheerful hydrating water droplet with cucumber slices during breaks and splash celebration."
        case .ollie:
            return "Fluffy nocturnal owl with big warm lenses, feather tufts, and flapping wing celebrations."
        case .mochi:
            return "Serene rounded river stone with a blooming four-leaf head sprout and calming breathing."
        case .pixel:
            return "Vintage mini-CRT monitor with springy cat-ear antennas and animated 8-bit digital expressions."
        }
    }
}

public final class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    // Keys
    private enum Keys {
        static let shortBreakInterval = "iris_shortBreakInterval"
        static let shortBreakDuration = "iris_shortBreakDuration"
        static let longBreakInterval = "iris_longBreakInterval"
        static let longBreakDuration = "iris_longBreakDuration"
        static let idleThreshold = "iris_idleThreshold"
        static let discipline = "iris_discipline"
        static let soundTheme = "iris_soundTheme"
        static let soundEnabled = "iris_soundEnabled"
        static let soundVolume = "iris_soundVolume"
        static let playStartSound = "iris_playStartSound"
        static let playEndSound = "iris_playEndSound"
        static let ambientVisual = "iris_ambientVisual"
        static let pauseOnScreenShare = "iris_pauseOnScreenShare"
        static let pauseOnCameraMic = "iris_pauseOnCameraMic"
        static let blinkReminderEnabled = "iris_blinkReminderEnabled"
        static let blinkReminderInterval = "iris_blinkReminderInterval"
        static let postureReminderEnabled = "iris_postureReminderEnabled"
        static let postureReminderInterval = "iris_postureReminderInterval"
        static let dailySnoozeLimit = "iris_dailySnoozeLimit"

        // Tactile & Visual Features
        static let breakStyle = "iris_breakStyle" // "liquidGlass" or "splitScreen"
        static let screenTexture = "iris_screenTexture" // "leather", "linen", "cuttingMat", "brushedMetal"
        static let textureColor = "iris_textureColor" // "tan", "black", "blue", "green", "purple"
        static let reminderAnimation = "iris_reminderAnimation" // "pill", "orb", "held", "combined"
        static let waterReminderEnabled = "iris_waterReminderEnabled"
        static let waterReminderInterval = "iris_waterReminderInterval"
        static let stretchReminderEnabled = "iris_stretchReminderEnabled"
        static let stretchReminderInterval = "iris_stretchReminderInterval"
        static let deepBreathReminderEnabled = "iris_deepBreathReminderEnabled"
        static let deepBreathReminderInterval = "iris_deepBreathReminderInterval"
        static let lockScreenWidgetEnabled = "iris_lockScreenWidgetEnabled"
        static let lockScreenLiquidGlass = "iris_lockScreenLiquidGlass"
        static let lockScreenOverScreenSaver = "iris_lockScreenOverScreenSaver"
        static let lockScreenVerticalOffset = "iris_lockScreenVerticalOffset"
        static let plannedBreaksData = "iris_plannedBreaksData"
        static let doubleEscapeAction = "iris_doubleEscapeAction"
        static let endBreakEarlyIfNearlyDone = "iris_endBreakEarlyIfNearlyDone"
        static let lockMacOnBreakStart = "iris_lockMacOnBreakStart"
        static let autoStartOnLaunch = "iris_autoStartOnLaunch"
        static let pauseMediaOnBreak = "iris_pauseMediaOnBreak"
        static let trackpadHapticsEnabled = "iris_trackpadHapticsEnabled"
        static let screenEdgeGlowEnabled = "iris_screenEdgeGlowEnabled"
        static let screenEdgeGlowLeadTime = "iris_screenEdgeGlowLeadTime"
        static let autoMuteSoundWhenVideoPlaying = "iris_autoMuteSoundWhenVideoPlaying"
        static let autoMuteAudioOnBreak = "iris_autoMuteAudioOnBreak"
        static let wellnessVerticalPosition = "iris_wellnessVerticalPosition"
        static let wellnessHorizontalPosition = "iris_wellnessHorizontalPosition"
        static let uiStyle = "iris_uiStyle"
        static let activeMascot = "iris_activeMascot"
        static let playfulSoundsEnabled = "iris_playfulSoundsEnabled"
        static let dailyBreakGoal = "iris_dailyBreakGoal"
    }

    @Published public var shortBreakInterval: TimeInterval {
        didSet { defaults.set(shortBreakInterval, forKey: Keys.shortBreakInterval) }
    }

    @Published public var shortBreakDuration: TimeInterval {
        didSet { defaults.set(shortBreakDuration, forKey: Keys.shortBreakDuration) }
    }

    @Published public var longBreakInterval: TimeInterval {
        didSet { defaults.set(longBreakInterval, forKey: Keys.longBreakInterval) }
    }

    @Published public var longBreakDuration: TimeInterval {
        didSet { defaults.set(longBreakDuration, forKey: Keys.longBreakDuration) }
    }

    @Published public var idleThreshold: TimeInterval {
        didSet { defaults.set(idleThreshold, forKey: Keys.idleThreshold) }
    }

    @Published public var discipline: DisciplineLevel {
        didSet { defaults.set(discipline.rawValue, forKey: Keys.discipline) }
    }

    @Published public var soundTheme: String {
        didSet { defaults.set(soundTheme, forKey: Keys.soundTheme) }
    }

    @Published public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.soundEnabled) }
    }

    @Published public var playStartSound: Bool {
        didSet { defaults.set(playStartSound, forKey: Keys.playStartSound) }
    }

    @Published public var playEndSound: Bool {
        didSet { defaults.set(playEndSound, forKey: Keys.playEndSound) }
    }

    @Published public var soundVolume: Double {
        didSet { defaults.set(soundVolume, forKey: Keys.soundVolume) }
    }

    @Published public var ambientVisual: String {
        didSet { defaults.set(ambientVisual, forKey: Keys.ambientVisual) }
    }

    @Published public var pauseOnScreenShare: Bool {
        didSet { defaults.set(pauseOnScreenShare, forKey: Keys.pauseOnScreenShare) }
    }

    @Published public var pauseOnCameraMic: Bool {
        didSet { defaults.set(pauseOnCameraMic, forKey: Keys.pauseOnCameraMic) }
    }

    @Published public var blinkReminderEnabled: Bool {
        didSet { defaults.set(blinkReminderEnabled, forKey: Keys.blinkReminderEnabled) }
    }

    @Published public var blinkReminderInterval: TimeInterval {
        didSet { defaults.set(blinkReminderInterval, forKey: Keys.blinkReminderInterval) }
    }

    @Published public var postureReminderEnabled: Bool {
        didSet { defaults.set(postureReminderEnabled, forKey: Keys.postureReminderEnabled) }
    }

    @Published public var postureReminderInterval: TimeInterval {
        didSet { defaults.set(postureReminderInterval, forKey: Keys.postureReminderInterval) }
    }

    @Published public var dailySnoozeLimit: Int {
        didSet { defaults.set(dailySnoozeLimit, forKey: Keys.dailySnoozeLimit) }
    }

    // MARK: - Tactile & Visual Features
    @Published public var breakStyle: String {
        didSet { defaults.set(breakStyle, forKey: Keys.breakStyle) }
    }

    @Published public var screenTexture: String {
        didSet { defaults.set(screenTexture, forKey: Keys.screenTexture) }
    }

    @Published public var textureColor: String {
        didSet { defaults.set(textureColor, forKey: Keys.textureColor) }
    }

    @Published public var reminderAnimation: String {
        didSet { defaults.set(reminderAnimation, forKey: Keys.reminderAnimation) }
    }

    @Published public var waterReminderEnabled: Bool {
        didSet { defaults.set(waterReminderEnabled, forKey: Keys.waterReminderEnabled) }
    }

    @Published public var waterReminderInterval: TimeInterval {
        didSet { defaults.set(waterReminderInterval, forKey: Keys.waterReminderInterval) }
    }

    @Published public var stretchReminderEnabled: Bool {
        didSet { defaults.set(stretchReminderEnabled, forKey: Keys.stretchReminderEnabled) }
    }

    @Published public var stretchReminderInterval: TimeInterval {
        didSet { defaults.set(stretchReminderInterval, forKey: Keys.stretchReminderInterval) }
    }

    @Published public var deepBreathReminderEnabled: Bool {
        didSet { defaults.set(deepBreathReminderEnabled, forKey: Keys.deepBreathReminderEnabled) }
    }

    @Published public var deepBreathReminderInterval: TimeInterval {
        didSet { defaults.set(deepBreathReminderInterval, forKey: Keys.deepBreathReminderInterval) }
    }

    @Published public var lockScreenWidgetEnabled: Bool {
        didSet { defaults.set(lockScreenWidgetEnabled, forKey: Keys.lockScreenWidgetEnabled) }
    }

    @Published public var lockScreenLiquidGlass: Bool {
        didSet { defaults.set(lockScreenLiquidGlass, forKey: Keys.lockScreenLiquidGlass) }
    }

    @Published public var lockScreenOverScreenSaver: Bool {
        didSet { defaults.set(lockScreenOverScreenSaver, forKey: Keys.lockScreenOverScreenSaver) }
    }

    @Published public var lockScreenVerticalOffset: Double {
        didSet { defaults.set(lockScreenVerticalOffset, forKey: Keys.lockScreenVerticalOffset) }
    }

    @Published public var plannedBreaks: [PlannedBreak] {
        didSet {
            if let encoded = try? JSONEncoder().encode(plannedBreaks) {
                defaults.set(encoded, forKey: Keys.plannedBreaksData)
            }
        }
    }

    @Published public var doubleEscapeAction: String {
        didSet { defaults.set(doubleEscapeAction, forKey: Keys.doubleEscapeAction) }
    }

    @Published public var endBreakEarlyIfNearlyDone: Bool {
        didSet { defaults.set(endBreakEarlyIfNearlyDone, forKey: Keys.endBreakEarlyIfNearlyDone) }
    }

    @Published public var lockMacOnBreakStart: Bool {
        didSet { defaults.set(lockMacOnBreakStart, forKey: Keys.lockMacOnBreakStart) }
    }

    @Published public var autoStartOnLaunch: Bool {
        didSet { defaults.set(autoStartOnLaunch, forKey: Keys.autoStartOnLaunch) }
    }

    @Published public var pauseMediaOnBreak: Bool {
        didSet { defaults.set(pauseMediaOnBreak, forKey: Keys.pauseMediaOnBreak) }
    }

    @Published public var trackpadHapticsEnabled: Bool {
        didSet { defaults.set(trackpadHapticsEnabled, forKey: Keys.trackpadHapticsEnabled) }
    }

    @Published public var screenEdgeGlowEnabled: Bool {
        didSet { defaults.set(screenEdgeGlowEnabled, forKey: Keys.screenEdgeGlowEnabled) }
    }

    @Published public var screenEdgeGlowLeadTime: Int {
        didSet { defaults.set(screenEdgeGlowLeadTime, forKey: Keys.screenEdgeGlowLeadTime) }
    }

    @Published public var autoMuteSoundWhenVideoPlaying: Bool {
        didSet { defaults.set(autoMuteSoundWhenVideoPlaying, forKey: Keys.autoMuteSoundWhenVideoPlaying) }
    }

    @Published public var autoMuteAudioOnBreak: Bool {
        didSet { defaults.set(autoMuteAudioOnBreak, forKey: Keys.autoMuteAudioOnBreak) }
    }

    @Published public var wellnessVerticalPosition: Double {
        didSet { defaults.set(wellnessVerticalPosition, forKey: Keys.wellnessVerticalPosition) }
    }

    @Published public var wellnessHorizontalPosition: Double {
        didSet { defaults.set(wellnessHorizontalPosition, forKey: Keys.wellnessHorizontalPosition) }
    }

    @Published public var uiStyle: IrisUIStyle {
        didSet { defaults.set(uiStyle.rawValue, forKey: Keys.uiStyle) }
    }

    @Published public var activeMascot: MascotCharacter {
        didSet { defaults.set(activeMascot.rawValue, forKey: Keys.activeMascot) }
    }

    @Published public var playfulSoundsEnabled: Bool {
        didSet { defaults.set(playfulSoundsEnabled, forKey: Keys.playfulSoundsEnabled) }
    }

    @Published public var dailyBreakGoal: Int {
        didSet { defaults.set(dailyBreakGoal, forKey: Keys.dailyBreakGoal) }
    }

    public var isPlayful: Bool {
        uiStyle == .playful
    }

    private init() {
        let d = UserDefaults.standard
        
        self.shortBreakInterval = d.object(forKey: Keys.shortBreakInterval) != nil ? d.double(forKey: Keys.shortBreakInterval) : 20 * 60 // 20m
        self.shortBreakDuration = d.object(forKey: Keys.shortBreakDuration) != nil ? d.double(forKey: Keys.shortBreakDuration) : 20 // 20s
        self.longBreakInterval = d.object(forKey: Keys.longBreakInterval) != nil ? d.double(forKey: Keys.longBreakInterval) : 60 * 60 // 60m
        self.longBreakDuration = d.object(forKey: Keys.longBreakDuration) != nil ? d.double(forKey: Keys.longBreakDuration) : 5 * 60 // 5m
        self.idleThreshold = d.object(forKey: Keys.idleThreshold) != nil ? d.double(forKey: Keys.idleThreshold) : 3 * 60 // 3m
        
        if let rawDiscipline = d.string(forKey: Keys.discipline), let disc = DisciplineLevel(rawValue: rawDiscipline) {
            self.discipline = disc
        } else {
            self.discipline = .gentle
        }

        self.soundTheme = d.string(forKey: Keys.soundTheme) ?? "bell"
        self.soundEnabled = d.object(forKey: Keys.soundEnabled) != nil ? d.bool(forKey: Keys.soundEnabled) : true
        self.playStartSound = d.object(forKey: Keys.playStartSound) != nil ? d.bool(forKey: Keys.playStartSound) : true
        self.playEndSound = d.object(forKey: Keys.playEndSound) != nil ? d.bool(forKey: Keys.playEndSound) : true
        self.soundVolume = d.object(forKey: Keys.soundVolume) != nil ? d.double(forKey: Keys.soundVolume) : 0.8
        self.ambientVisual = d.string(forKey: Keys.ambientVisual) ?? "liquid-glass"
        self.pauseOnScreenShare = d.object(forKey: Keys.pauseOnScreenShare) != nil ? d.bool(forKey: Keys.pauseOnScreenShare) : true
        self.pauseOnCameraMic = d.object(forKey: Keys.pauseOnCameraMic) != nil ? d.bool(forKey: Keys.pauseOnCameraMic) : true

        self.blinkReminderEnabled = d.object(forKey: Keys.blinkReminderEnabled) != nil ? d.bool(forKey: Keys.blinkReminderEnabled) : true
        self.blinkReminderInterval = d.object(forKey: Keys.blinkReminderInterval) != nil ? d.double(forKey: Keys.blinkReminderInterval) : 5 * 60
        self.postureReminderEnabled = d.object(forKey: Keys.postureReminderEnabled) != nil ? d.bool(forKey: Keys.postureReminderEnabled) : true
        self.postureReminderInterval = d.object(forKey: Keys.postureReminderInterval) != nil ? d.double(forKey: Keys.postureReminderInterval) : 15 * 60
        self.dailySnoozeLimit = d.object(forKey: Keys.dailySnoozeLimit) != nil ? d.integer(forKey: Keys.dailySnoozeLimit) : 5

        // Tactile & Visual defaults
        self.breakStyle = d.string(forKey: Keys.breakStyle) ?? "splitScreen"
        self.screenTexture = d.string(forKey: Keys.screenTexture) ?? "leather"
        self.textureColor = d.string(forKey: Keys.textureColor) ?? "tan"
        self.reminderAnimation = d.string(forKey: Keys.reminderAnimation) ?? "pill"

        self.waterReminderEnabled = d.object(forKey: Keys.waterReminderEnabled) != nil ? d.bool(forKey: Keys.waterReminderEnabled) : true
        self.waterReminderInterval = d.object(forKey: Keys.waterReminderInterval) != nil ? d.double(forKey: Keys.waterReminderInterval) : 30 * 60
        self.stretchReminderEnabled = d.object(forKey: Keys.stretchReminderEnabled) != nil ? d.bool(forKey: Keys.stretchReminderEnabled) : true
        self.stretchReminderInterval = d.object(forKey: Keys.stretchReminderInterval) != nil ? d.double(forKey: Keys.stretchReminderInterval) : 45 * 60
        self.deepBreathReminderEnabled = d.object(forKey: Keys.deepBreathReminderEnabled) != nil ? d.bool(forKey: Keys.deepBreathReminderEnabled) : true
        self.deepBreathReminderInterval = d.object(forKey: Keys.deepBreathReminderInterval) != nil ? d.double(forKey: Keys.deepBreathReminderInterval) : 20 * 60

        self.lockScreenWidgetEnabled = d.object(forKey: Keys.lockScreenWidgetEnabled) != nil ? d.bool(forKey: Keys.lockScreenWidgetEnabled) : true
        self.lockScreenLiquidGlass = d.object(forKey: Keys.lockScreenLiquidGlass) != nil ? d.bool(forKey: Keys.lockScreenLiquidGlass) : true
        self.lockScreenOverScreenSaver = d.object(forKey: Keys.lockScreenOverScreenSaver) != nil ? d.bool(forKey: Keys.lockScreenOverScreenSaver) : true
        self.lockScreenVerticalOffset = d.object(forKey: Keys.lockScreenVerticalOffset) != nil ? d.double(forKey: Keys.lockScreenVerticalOffset) : 0.0

        self.doubleEscapeAction = d.string(forKey: Keys.doubleEscapeAction) ?? "snooze5m"
        self.endBreakEarlyIfNearlyDone = d.object(forKey: Keys.endBreakEarlyIfNearlyDone) != nil ? d.bool(forKey: Keys.endBreakEarlyIfNearlyDone) : true
        self.lockMacOnBreakStart = d.object(forKey: Keys.lockMacOnBreakStart) != nil ? d.bool(forKey: Keys.lockMacOnBreakStart) : false
        self.autoStartOnLaunch = d.object(forKey: Keys.autoStartOnLaunch) != nil ? d.bool(forKey: Keys.autoStartOnLaunch) : true
        self.pauseMediaOnBreak = d.object(forKey: Keys.pauseMediaOnBreak) != nil ? d.bool(forKey: Keys.pauseMediaOnBreak) : true
        self.trackpadHapticsEnabled = d.object(forKey: Keys.trackpadHapticsEnabled) != nil ? d.bool(forKey: Keys.trackpadHapticsEnabled) : true
        self.screenEdgeGlowEnabled = d.object(forKey: Keys.screenEdgeGlowEnabled) != nil ? d.bool(forKey: Keys.screenEdgeGlowEnabled) : true
        self.screenEdgeGlowLeadTime = d.object(forKey: Keys.screenEdgeGlowLeadTime) != nil ? max(5, d.integer(forKey: Keys.screenEdgeGlowLeadTime)) : 30
        self.autoMuteSoundWhenVideoPlaying = d.object(forKey: Keys.autoMuteSoundWhenVideoPlaying) != nil ? d.bool(forKey: Keys.autoMuteSoundWhenVideoPlaying) : true
        self.autoMuteAudioOnBreak = d.object(forKey: Keys.autoMuteAudioOnBreak) != nil ? d.bool(forKey: Keys.autoMuteAudioOnBreak) : true
        let rawVertical = d.object(forKey: Keys.wellnessVerticalPosition) != nil ? d.double(forKey: Keys.wellnessVerticalPosition) : 0.0625
        self.wellnessVerticalPosition = min(max(rawVertical, 0.02), 0.90)
        let rawHorizontal = d.object(forKey: Keys.wellnessHorizontalPosition) != nil ? d.double(forKey: Keys.wellnessHorizontalPosition) : 0.50
        self.wellnessHorizontalPosition = min(max(rawHorizontal, 0.05), 0.95)

        if let rawStyle = d.string(forKey: Keys.uiStyle), let style = IrisUIStyle(rawValue: rawStyle) {
            self.uiStyle = style
        } else {
            self.uiStyle = .playful
        }

        if let rawMascot = d.string(forKey: Keys.activeMascot), let mascot = MascotCharacter(rawValue: rawMascot) {
            self.activeMascot = mascot
        } else {
            self.activeMascot = .iris
        }
        self.playfulSoundsEnabled = d.object(forKey: Keys.playfulSoundsEnabled) != nil ? d.bool(forKey: Keys.playfulSoundsEnabled) : true
        self.dailyBreakGoal = d.object(forKey: Keys.dailyBreakGoal) != nil ? max(1, d.integer(forKey: Keys.dailyBreakGoal)) : 8

        if let data = d.data(forKey: Keys.plannedBreaksData),
           let decoded = try? JSONDecoder().decode([PlannedBreak].self, from: data) {
            self.plannedBreaks = decoded
        } else {
            self.plannedBreaks = PlannedBreak.defaults
        }
    }
}
