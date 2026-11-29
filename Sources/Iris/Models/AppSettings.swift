import Foundation
import SwiftUI
import Combine

public enum IrisUIStyle: String, CaseIterable, Identifiable {
    case playful = "playful"
    case classic = "classic"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .playful: return "Playful (Tactile 3D)"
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

public enum MascotCharacter: String, CaseIterable, Identifiable, Sendable {
    case ollie = "ollie"
    case pip = "pip"
    case koa = "koa"
    case barnaby = "barnaby"
    case finley = "finley"

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .ollie: return "Ollie"
        case .pip: return "Pip"
        case .koa: return "Koa"
        case .barnaby: return "Barnaby"
        case .finley: return "Finley"
        }
    }

    public var title: String {
        switch self {
        case .ollie: return "Ollie (20/20 Owl)"
        case .pip: return "Pip (Tree Frog)"
        case .koa: return "Koa (Zen Koala)"
        case .barnaby: return "Barnaby (Curious Bunny)"
        case .finley: return "Finley (Sea Otter)"
        }
    }

    public var description: String {
        switch self {
        case .ollie:
            return "Wise nocturnal owl with 20/20 vision goggles, feather tufts, and flapping wing celebrations."
        case .pip:
            return "Vibrant tree frog with huge golden eyes and suction-pad paws, reminding you to blink and stay hydrated."
        case .koa:
            return "Peaceful eucalyptus koala with fuzzy ears and a leafy snack, champion of slow pauses and posture relaxation."
        case .barnaby:
            return "Alert meadow bunny with tall twitching ears, encouraging you to look 20 feet into the distance."
        case .finley:
            return "Playful river otter with cozy face-rubbing paws and water splashes, relieving eye strain and tension."
        }
    }
}

public enum StatsFlankStyle: String, CaseIterable, Identifiable {
    case breakdown = "breakdown"
    case companion = "companion"
    case sparkline = "sparkline"
    case legend = "legend"
    case minimal = "minimal"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .breakdown: return "Ring Breakdown"
        case .companion: return "Mascot Companion"
        case .sparkline: return "7-Day Sparkline"
        case .legend: return "Activity Legend"
        case .minimal: return "Minimal (None)"
        }
    }

    public var subtitle: String {
        switch self {
        case .breakdown: return "Compliance & Habit counts"
        case .companion: return "Reactive mascot & next rest"
        case .sparkline: return "7-day bars & weekly peak"
        case .legend: return "Shape & color ring key"
        case .minimal: return "Centered Living Iris only"
        }
    }

    public var description: String {
        switch self {
        case .breakdown:
            return "Flanks the Living Iris with large Break Compliance (%) and Micro-Habit counter cards."
        case .companion:
            return "Flanks the Living Iris with your reactive mascot companion and a live next rest countdown / Rest Now action."
        case .sparkline:
            return "Flanks the Living Iris with a 7-day trend bar chart and your weekly peak score & active-day summary."
        case .legend:
            return "Flanks the Living Iris with a color- and shape-coded metric key beside the gauge."
        case .minimal:
            return "Displays only the centered Living Iris eye gauge with open Liquid Glass breathing room."
        }
    }

    public var icon: String {
        switch self {
        case .breakdown: return "chart.bar.xaxis"
        case .companion: return "sparkles"
        case .sparkline: return "waveform.path.ecg"
        case .legend: return "list.bullet.rectangle"
        case .minimal: return "circle"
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
        static let reminderAnimation = "iris_reminderAnimation" // "glassPill", "glassOrb", "mascotCard"
        static let reminderAnimationMigratedV2 = "iris_reminderAnimationMigratedV2"
        static let holdToConfirmEnabled = "iris_holdToConfirmEnabled"
        static let orbColorPreset = "iris_orbColorPreset"
        static let orbPopHapticEnabled = "iris_orbPopHapticEnabled"
        static let wellnessPopupSize = "iris_wellnessPopupSize"
        static let wellnessPopupScale = "iris_wellnessPopupScale"
        static let wellnessPopupDuration = "iris_wellnessPopupDuration"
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
        static let showBreathingGuide = "iris_showBreathingGuide"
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
        static let companionEnabled = "iris_companionEnabled"
        static let activeMascot = "iris_activeMascot"
        static let playfulSoundsEnabled = "iris_playfulSoundsEnabled"
        static let dailyBreakGoal = "iris_dailyBreakGoal"
        static let statsFlankStyle = "iris_statsFlankStyle"
        static let showMenuBarTimer = "iris_showMenuBarTimer"
        static let notchWhisperEnabled = "iris_notchWhisperEnabled"
        static let notchWhisperLeadTime = "iris_notchWhisperLeadTime"
        static let colorTheme = "iris_colorTheme"
        static let isCrunchPauseEnabled = "iris_crunchPauseEnabled"
        static let tactileSoundDelightsEnabled = "iris_tactileSoundDelightsEnabled"
        static let contextualCopyEnabled = "iris_contextualCopyEnabled"
        static let companionChattiness = "iris_companionChattiness_v1"
        static let companionTone = "iris_companionTone_v1"
        static let mascotSoundsEnabled = "iris_mascotSoundsEnabled_v1"
        static let squadModeEnabled = "iris_squadModeEnabled_v1"
    }

    public static func clamp(_ value: Double, min minVal: Double, max maxVal: Double, fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return Swift.min(Swift.max(value, minVal), maxVal)
    }

    public static func clampInt(_ value: Int, min minVal: Int, max maxVal: Int) -> Int {
        Swift.min(Swift.max(value, minVal), maxVal)
    }

    @Published public var shortBreakInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(shortBreakInterval, min: 60, max: 43200, fallback: 1200)
            if clamped != shortBreakInterval { shortBreakInterval = clamped; return }
            defaults.set(shortBreakInterval, forKey: Keys.shortBreakInterval)
        }
    }

    @Published public var shortBreakDuration: TimeInterval {
        didSet {
            let clamped = Self.clamp(shortBreakDuration, min: 5, max: 600, fallback: 20)
            if clamped != shortBreakDuration { shortBreakDuration = clamped; return }
            defaults.set(shortBreakDuration, forKey: Keys.shortBreakDuration)
        }
    }

    @Published public var longBreakInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(longBreakInterval, min: 300, max: 86400, fallback: 3600)
            if clamped != longBreakInterval { longBreakInterval = clamped; return }
            defaults.set(longBreakInterval, forKey: Keys.longBreakInterval)
        }
    }

    @Published public var longBreakDuration: TimeInterval {
        didSet {
            let clamped = Self.clamp(longBreakDuration, min: 60, max: 3600, fallback: 300)
            if clamped != longBreakDuration { longBreakDuration = clamped; return }
            defaults.set(longBreakDuration, forKey: Keys.longBreakDuration)
        }
    }

    @Published public var idleThreshold: TimeInterval {
        didSet {
            let clamped = Self.clamp(idleThreshold, min: 30, max: 7200, fallback: 180)
            if clamped != idleThreshold { idleThreshold = clamped; return }
            defaults.set(idleThreshold, forKey: Keys.idleThreshold)
        }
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
        didSet {
            let clamped = Self.clamp(soundVolume, min: 0.0, max: 1.0, fallback: 0.8)
            if clamped != soundVolume { soundVolume = clamped; return }
            defaults.set(soundVolume, forKey: Keys.soundVolume)
        }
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
        didSet {
            let clamped = Self.clamp(blinkReminderInterval, min: 60, max: 43200, fallback: 300)
            if clamped != blinkReminderInterval { blinkReminderInterval = clamped; return }
            defaults.set(blinkReminderInterval, forKey: Keys.blinkReminderInterval)
        }
    }

    @Published public var postureReminderEnabled: Bool {
        didSet { defaults.set(postureReminderEnabled, forKey: Keys.postureReminderEnabled) }
    }

    @Published public var postureReminderInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(postureReminderInterval, min: 60, max: 43200, fallback: 900)
            if clamped != postureReminderInterval { postureReminderInterval = clamped; return }
            defaults.set(postureReminderInterval, forKey: Keys.postureReminderInterval)
        }
    }

    @Published public var dailySnoozeLimit: Int {
        didSet {
            let clamped = Self.clampInt(dailySnoozeLimit, min: 0, max: 20)
            if clamped != dailySnoozeLimit { dailySnoozeLimit = clamped; return }
            defaults.set(dailySnoozeLimit, forKey: Keys.dailySnoozeLimit)
        }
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

    @Published public var holdToConfirmEnabled: Bool {
        didSet { defaults.set(holdToConfirmEnabled, forKey: Keys.holdToConfirmEnabled) }
    }

    public var reminderStyle: ReminderAnimationStyle {
        get { ReminderAnimationStyle.fromStoredValue(reminderAnimation) ?? .glassPill }
        set { reminderAnimation = newValue.rawValue }
    }

    @Published public var waterReminderEnabled: Bool {
        didSet { defaults.set(waterReminderEnabled, forKey: Keys.waterReminderEnabled) }
    }

    @Published public var waterReminderInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(waterReminderInterval, min: 60, max: 43200, fallback: 1800)
            if clamped != waterReminderInterval { waterReminderInterval = clamped; return }
            defaults.set(waterReminderInterval, forKey: Keys.waterReminderInterval)
        }
    }

    @Published public var stretchReminderEnabled: Bool {
        didSet { defaults.set(stretchReminderEnabled, forKey: Keys.stretchReminderEnabled) }
    }

    @Published public var stretchReminderInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(stretchReminderInterval, min: 60, max: 43200, fallback: 2700)
            if clamped != stretchReminderInterval { stretchReminderInterval = clamped; return }
            defaults.set(stretchReminderInterval, forKey: Keys.stretchReminderInterval)
        }
    }

    @Published public var deepBreathReminderEnabled: Bool {
        didSet { defaults.set(deepBreathReminderEnabled, forKey: Keys.deepBreathReminderEnabled) }
    }

    @Published public var deepBreathReminderInterval: TimeInterval {
        didSet {
            let clamped = Self.clamp(deepBreathReminderInterval, min: 60, max: 43200, fallback: 1200)
            if clamped != deepBreathReminderInterval { deepBreathReminderInterval = clamped; return }
            defaults.set(deepBreathReminderInterval, forKey: Keys.deepBreathReminderInterval)
        }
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
        didSet {
            let clamped = Self.clamp(lockScreenVerticalOffset, min: -250, max: 250, fallback: 0.0)
            if clamped != lockScreenVerticalOffset { lockScreenVerticalOffset = clamped; return }
            defaults.set(lockScreenVerticalOffset, forKey: Keys.lockScreenVerticalOffset)
        }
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

    @Published public var showBreathingGuide: Bool {
        didSet { defaults.set(showBreathingGuide, forKey: Keys.showBreathingGuide) }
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
        didSet {
            let clamped = Self.clampInt(screenEdgeGlowLeadTime, min: 5, max: 120)
            if clamped != screenEdgeGlowLeadTime { screenEdgeGlowLeadTime = clamped; return }
            defaults.set(screenEdgeGlowLeadTime, forKey: Keys.screenEdgeGlowLeadTime)
        }
    }

    @Published public var autoMuteSoundWhenVideoPlaying: Bool {
        didSet { defaults.set(autoMuteSoundWhenVideoPlaying, forKey: Keys.autoMuteSoundWhenVideoPlaying) }
    }

    @Published public var autoMuteAudioOnBreak: Bool {
        didSet { defaults.set(autoMuteAudioOnBreak, forKey: Keys.autoMuteAudioOnBreak) }
    }

    @Published public var wellnessVerticalPosition: Double {
        didSet {
            let clamped = Self.clamp(wellnessVerticalPosition, min: 0.02, max: 0.90, fallback: 0.0625)
            if clamped != wellnessVerticalPosition { wellnessVerticalPosition = clamped; return }
            defaults.set(wellnessVerticalPosition, forKey: Keys.wellnessVerticalPosition)
        }
    }

    @Published public var wellnessHorizontalPosition: Double {
        didSet {
            let clamped = Self.clamp(wellnessHorizontalPosition, min: 0.05, max: 0.95, fallback: 0.50)
            if clamped != wellnessHorizontalPosition { wellnessHorizontalPosition = clamped; return }
            defaults.set(wellnessHorizontalPosition, forKey: Keys.wellnessHorizontalPosition)
        }
    }

    @Published public var uiStyle: IrisUIStyle {
        didSet { defaults.set(uiStyle.rawValue, forKey: Keys.uiStyle) }
    }

    @Published public var companionEnabled: Bool {
        didSet { defaults.set(companionEnabled, forKey: Keys.companionEnabled) }
    }

    @Published public var activeMascot: MascotCharacter {
        didSet { defaults.set(activeMascot.rawValue, forKey: Keys.activeMascot) }
    }

    @Published public var playfulSoundsEnabled: Bool {
        didSet { defaults.set(playfulSoundsEnabled, forKey: Keys.playfulSoundsEnabled) }
    }

    @Published public var dailyBreakGoal: Int {
        didSet {
            let clamped = Self.clampInt(dailyBreakGoal, min: 1, max: 50)
            if clamped != dailyBreakGoal { dailyBreakGoal = clamped; return }
            defaults.set(dailyBreakGoal, forKey: Keys.dailyBreakGoal)
        }
    }

    @Published public var statsFlankStyle: StatsFlankStyle {
        didSet { defaults.set(statsFlankStyle.rawValue, forKey: Keys.statsFlankStyle) }
    }

    @Published public var showMenuBarTimer: Bool {
        didSet { defaults.set(showMenuBarTimer, forKey: Keys.showMenuBarTimer) }
    }

    @Published public var notchWhisperEnabled: Bool {
        didSet { defaults.set(notchWhisperEnabled, forKey: Keys.notchWhisperEnabled) }
    }

    @Published public var notchWhisperLeadTime: Int {
        didSet {
            let clamped = Self.clampInt(notchWhisperLeadTime, min: 5, max: 120)
            if clamped != notchWhisperLeadTime { notchWhisperLeadTime = clamped; return }
            defaults.set(notchWhisperLeadTime, forKey: Keys.notchWhisperLeadTime)
        }
    }

    @Published public var colorTheme: IrisColorTheme {
        didSet { defaults.set(colorTheme.rawValue, forKey: Keys.colorTheme) }
    }

    @Published public var orbColorPreset: OrbColorPreset {
        didSet { defaults.set(orbColorPreset.rawValue, forKey: Keys.orbColorPreset) }
    }

    @Published public var orbPopHapticEnabled: Bool {
        didSet { defaults.set(orbPopHapticEnabled, forKey: Keys.orbPopHapticEnabled) }
    }

    @Published public var wellnessPopupSize: WellnessPopupSize {
        didSet {
            defaults.set(wellnessPopupSize.rawValue, forKey: Keys.wellnessPopupSize)
            let presetScale = Double(wellnessPopupSize.scaleFactor)
            if abs(wellnessPopupScale - presetScale) > 0.04 {
                wellnessPopupScale = presetScale
            }
        }
    }

    @Published public var wellnessPopupScale: Double {
        didSet {
            let clamped = Self.clamp(wellnessPopupScale, min: WellnessPopupMetrics.minScale, max: WellnessPopupMetrics.maxScale, fallback: WellnessPopupMetrics.defaultScale)
            if clamped != wellnessPopupScale { wellnessPopupScale = clamped; return }
            defaults.set(wellnessPopupScale, forKey: Keys.wellnessPopupScale)
        }
    }

    @Published public var wellnessPopupDuration: TimeInterval {
        didSet {
            let clamped = Self.clamp(wellnessPopupDuration, min: WellnessPopupMetrics.minDuration, max: WellnessPopupMetrics.maxDuration, fallback: WellnessPopupMetrics.defaultDuration)
            if clamped != wellnessPopupDuration { wellnessPopupDuration = clamped; return }
            defaults.set(wellnessPopupDuration, forKey: Keys.wellnessPopupDuration)
        }
    }

    @Published public var isCrunchPauseEnabled: Bool {
        didSet { defaults.set(isCrunchPauseEnabled, forKey: Keys.isCrunchPauseEnabled) }
    }

    @Published public var tactileSoundDelightsEnabled: Bool {
        didSet { defaults.set(tactileSoundDelightsEnabled, forKey: Keys.tactileSoundDelightsEnabled) }
    }

    @Published public var contextualCopyEnabled: Bool {
        didSet { defaults.set(contextualCopyEnabled, forKey: Keys.contextualCopyEnabled) }
    }

    @Published public var companionChattiness: CompanionChattiness {
        didSet { defaults.set(companionChattiness.rawValue, forKey: Keys.companionChattiness) }
    }

    @Published public var companionTone: DialogueTone {
        didSet { defaults.set(companionTone.rawValue, forKey: Keys.companionTone) }
    }

    @Published public var mascotSoundsEnabled: Bool {
        didSet { defaults.set(mascotSoundsEnabled, forKey: Keys.mascotSoundsEnabled) }
    }

    @Published public var squadModeEnabled: Bool {
        didSet { defaults.set(squadModeEnabled, forKey: Keys.squadModeEnabled) }
    }

    public var isPlayful: Bool {
        uiStyle == .playful
    }

    private init() {
        let d = UserDefaults.standard
        
        self.shortBreakInterval = Self.clamp(d.object(forKey: Keys.shortBreakInterval) != nil ? d.double(forKey: Keys.shortBreakInterval) : 20 * 60, min: 60, max: 43200, fallback: 1200)
        self.shortBreakDuration = Self.clamp(d.object(forKey: Keys.shortBreakDuration) != nil ? d.double(forKey: Keys.shortBreakDuration) : 20, min: 5, max: 600, fallback: 20)
        self.longBreakInterval = Self.clamp(d.object(forKey: Keys.longBreakInterval) != nil ? d.double(forKey: Keys.longBreakInterval) : 60 * 60, min: 300, max: 86400, fallback: 3600)
        self.longBreakDuration = Self.clamp(d.object(forKey: Keys.longBreakDuration) != nil ? d.double(forKey: Keys.longBreakDuration) : 5 * 60, min: 60, max: 3600, fallback: 300)
        self.idleThreshold = Self.clamp(d.object(forKey: Keys.idleThreshold) != nil ? d.double(forKey: Keys.idleThreshold) : 3 * 60, min: 30, max: 7200, fallback: 180)
        
        if let rawDiscipline = d.string(forKey: Keys.discipline), let disc = DisciplineLevel(rawValue: rawDiscipline) {
            self.discipline = disc
        } else {
            self.discipline = .gentle
        }

        self.soundTheme = d.string(forKey: Keys.soundTheme) ?? "bell"
        self.soundEnabled = d.object(forKey: Keys.soundEnabled) != nil ? d.bool(forKey: Keys.soundEnabled) : true
        self.playStartSound = d.object(forKey: Keys.playStartSound) != nil ? d.bool(forKey: Keys.playStartSound) : true
        self.playEndSound = d.object(forKey: Keys.playEndSound) != nil ? d.bool(forKey: Keys.playEndSound) : true
        self.soundVolume = Self.clamp(d.object(forKey: Keys.soundVolume) != nil ? d.double(forKey: Keys.soundVolume) : 0.8, min: 0.0, max: 1.0, fallback: 0.8)
        self.ambientVisual = d.string(forKey: Keys.ambientVisual) ?? "liquid-glass"
        self.pauseOnScreenShare = d.object(forKey: Keys.pauseOnScreenShare) != nil ? d.bool(forKey: Keys.pauseOnScreenShare) : true
        self.pauseOnCameraMic = d.object(forKey: Keys.pauseOnCameraMic) != nil ? d.bool(forKey: Keys.pauseOnCameraMic) : true

        self.blinkReminderEnabled = d.object(forKey: Keys.blinkReminderEnabled) != nil ? d.bool(forKey: Keys.blinkReminderEnabled) : true
        self.blinkReminderInterval = Self.clamp(d.object(forKey: Keys.blinkReminderInterval) != nil ? d.double(forKey: Keys.blinkReminderInterval) : 5 * 60, min: 60, max: 43200, fallback: 300)
        self.postureReminderEnabled = d.object(forKey: Keys.postureReminderEnabled) != nil ? d.bool(forKey: Keys.postureReminderEnabled) : true
        self.postureReminderInterval = Self.clamp(d.object(forKey: Keys.postureReminderInterval) != nil ? d.double(forKey: Keys.postureReminderInterval) : 15 * 60, min: 60, max: 43200, fallback: 900)
        self.dailySnoozeLimit = Self.clampInt(d.object(forKey: Keys.dailySnoozeLimit) != nil ? d.integer(forKey: Keys.dailySnoozeLimit) : 5, min: 0, max: 20)

        // Tactile & Visual defaults
        self.breakStyle = d.string(forKey: Keys.breakStyle) ?? "splitScreen"
        self.screenTexture = d.string(forKey: Keys.screenTexture) ?? "leather"
        self.textureColor = d.string(forKey: Keys.textureColor) ?? "tan"

        let hasStoredStyleKey = d.object(forKey: Keys.reminderAnimation) != nil
        let alreadyMigrated = d.bool(forKey: Keys.reminderAnimationMigratedV2)
        let currentHold = d.object(forKey: Keys.holdToConfirmEnabled) != nil ? d.bool(forKey: Keys.holdToConfirmEnabled) : false
        let migration = ReminderStyleMigration.migrate(
            rawValue: d.string(forKey: Keys.reminderAnimation),
            hasStoredKey: hasStoredStyleKey,
            alreadyMigrated: alreadyMigrated,
            currentHoldToConfirm: currentHold
        )
        self.reminderAnimation = migration.style.rawValue
        self.holdToConfirmEnabled = migration.holdToConfirmEnabled
        if migration.shouldPersistMigration || !alreadyMigrated {
            d.set(migration.style.rawValue, forKey: Keys.reminderAnimation)
            d.set(migration.holdToConfirmEnabled, forKey: Keys.holdToConfirmEnabled)
            d.set(true, forKey: Keys.reminderAnimationMigratedV2)
        }

        self.waterReminderEnabled = d.object(forKey: Keys.waterReminderEnabled) != nil ? d.bool(forKey: Keys.waterReminderEnabled) : true
        self.waterReminderInterval = Self.clamp(d.object(forKey: Keys.waterReminderInterval) != nil ? d.double(forKey: Keys.waterReminderInterval) : 30 * 60, min: 60, max: 43200, fallback: 1800)
        self.stretchReminderEnabled = d.object(forKey: Keys.stretchReminderEnabled) != nil ? d.bool(forKey: Keys.stretchReminderEnabled) : true
        self.stretchReminderInterval = Self.clamp(d.object(forKey: Keys.stretchReminderInterval) != nil ? d.double(forKey: Keys.stretchReminderInterval) : 45 * 60, min: 60, max: 43200, fallback: 2700)
        self.deepBreathReminderEnabled = d.object(forKey: Keys.deepBreathReminderEnabled) != nil ? d.bool(forKey: Keys.deepBreathReminderEnabled) : true
        self.deepBreathReminderInterval = Self.clamp(d.object(forKey: Keys.deepBreathReminderInterval) != nil ? d.double(forKey: Keys.deepBreathReminderInterval) : 20 * 60, min: 60, max: 43200, fallback: 1200)

        self.lockScreenWidgetEnabled = d.object(forKey: Keys.lockScreenWidgetEnabled) != nil ? d.bool(forKey: Keys.lockScreenWidgetEnabled) : true
        self.lockScreenLiquidGlass = d.object(forKey: Keys.lockScreenLiquidGlass) != nil ? d.bool(forKey: Keys.lockScreenLiquidGlass) : true
        self.lockScreenOverScreenSaver = d.object(forKey: Keys.lockScreenOverScreenSaver) != nil ? d.bool(forKey: Keys.lockScreenOverScreenSaver) : true
        self.lockScreenVerticalOffset = Self.clamp(d.object(forKey: Keys.lockScreenVerticalOffset) != nil ? d.double(forKey: Keys.lockScreenVerticalOffset) : 0.0, min: -250, max: 250, fallback: 0.0)

        self.doubleEscapeAction = d.string(forKey: Keys.doubleEscapeAction) ?? "snooze5m"
        self.endBreakEarlyIfNearlyDone = d.object(forKey: Keys.endBreakEarlyIfNearlyDone) != nil ? d.bool(forKey: Keys.endBreakEarlyIfNearlyDone) : true
        self.showBreathingGuide = d.object(forKey: Keys.showBreathingGuide) != nil ? d.bool(forKey: Keys.showBreathingGuide) : true
        self.autoStartOnLaunch = d.object(forKey: Keys.autoStartOnLaunch) != nil ? d.bool(forKey: Keys.autoStartOnLaunch) : true
        self.pauseMediaOnBreak = d.object(forKey: Keys.pauseMediaOnBreak) != nil ? d.bool(forKey: Keys.pauseMediaOnBreak) : true
        self.trackpadHapticsEnabled = d.object(forKey: Keys.trackpadHapticsEnabled) != nil ? d.bool(forKey: Keys.trackpadHapticsEnabled) : true
        self.screenEdgeGlowEnabled = d.object(forKey: Keys.screenEdgeGlowEnabled) != nil ? d.bool(forKey: Keys.screenEdgeGlowEnabled) : true
        self.screenEdgeGlowLeadTime = Self.clampInt(d.object(forKey: Keys.screenEdgeGlowLeadTime) != nil ? d.integer(forKey: Keys.screenEdgeGlowLeadTime) : 30, min: 5, max: 120)
        self.autoMuteSoundWhenVideoPlaying = d.object(forKey: Keys.autoMuteSoundWhenVideoPlaying) != nil ? d.bool(forKey: Keys.autoMuteSoundWhenVideoPlaying) : true
        self.autoMuteAudioOnBreak = d.object(forKey: Keys.autoMuteAudioOnBreak) != nil ? d.bool(forKey: Keys.autoMuteAudioOnBreak) : true
        self.wellnessVerticalPosition = Self.clamp(d.object(forKey: Keys.wellnessVerticalPosition) != nil ? d.double(forKey: Keys.wellnessVerticalPosition) : 0.0625, min: 0.02, max: 0.90, fallback: 0.0625)
        self.wellnessHorizontalPosition = Self.clamp(d.object(forKey: Keys.wellnessHorizontalPosition) != nil ? d.double(forKey: Keys.wellnessHorizontalPosition) : 0.50, min: 0.05, max: 0.95, fallback: 0.50)

        if let rawStyle = d.string(forKey: Keys.uiStyle), let style = IrisUIStyle(rawValue: rawStyle) {
            self.uiStyle = style
        } else {
            self.uiStyle = .playful
        }

        self.companionEnabled = d.object(forKey: Keys.companionEnabled) != nil ? d.bool(forKey: Keys.companionEnabled) : true

        if let rawMascot = d.string(forKey: Keys.activeMascot), let mascot = MascotCharacter(rawValue: rawMascot) {
            self.activeMascot = mascot
        } else {
            self.activeMascot = .ollie
        }
        self.playfulSoundsEnabled = d.object(forKey: Keys.playfulSoundsEnabled) != nil ? d.bool(forKey: Keys.playfulSoundsEnabled) : true
        self.dailyBreakGoal = Self.clampInt(d.object(forKey: Keys.dailyBreakGoal) != nil ? d.integer(forKey: Keys.dailyBreakGoal) : 8, min: 1, max: 50)

        if let rawFlank = d.string(forKey: Keys.statsFlankStyle), let flank = StatsFlankStyle(rawValue: rawFlank) {
            self.statsFlankStyle = flank
        } else {
            self.statsFlankStyle = .breakdown
        }
        self.showMenuBarTimer = d.object(forKey: Keys.showMenuBarTimer) != nil ? d.bool(forKey: Keys.showMenuBarTimer) : true
        self.notchWhisperEnabled = d.object(forKey: Keys.notchWhisperEnabled) != nil ? d.bool(forKey: Keys.notchWhisperEnabled) : true
        self.notchWhisperLeadTime = Self.clampInt(d.object(forKey: Keys.notchWhisperLeadTime) != nil ? d.integer(forKey: Keys.notchWhisperLeadTime) : 15, min: 5, max: 120)

        if let rawTheme = d.string(forKey: Keys.colorTheme), let parsedTheme = IrisColorTheme(rawValue: rawTheme) {
            self.colorTheme = parsedTheme
        } else {
            self.colorTheme = .biophilicSage
        }
        if let rawOrbPreset = d.string(forKey: Keys.orbColorPreset), let parsedOrbPreset = OrbColorPreset(rawValue: rawOrbPreset) {
            self.orbColorPreset = parsedOrbPreset
        } else {
            self.orbColorPreset = .irisTheme
        }
        self.orbPopHapticEnabled = d.object(forKey: Keys.orbPopHapticEnabled) != nil ? d.bool(forKey: Keys.orbPopHapticEnabled) : true

        let resolvedPopupSize: WellnessPopupSize
        if let rawPopupSize = d.string(forKey: Keys.wellnessPopupSize),
           let parsedSize = WellnessPopupSize(rawValue: rawPopupSize.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            resolvedPopupSize = parsedSize
        } else {
            resolvedPopupSize = .medium
        }
        self.wellnessPopupSize = resolvedPopupSize
        let initialScale: Double
        if d.object(forKey: Keys.wellnessPopupScale) != nil {
            initialScale = Self.clamp(d.double(forKey: Keys.wellnessPopupScale), min: WellnessPopupMetrics.minScale, max: WellnessPopupMetrics.maxScale, fallback: WellnessPopupMetrics.defaultScale)
        } else {
            initialScale = Double(resolvedPopupSize.scaleFactor)
        }
        self.wellnessPopupScale = initialScale
        self.wellnessPopupDuration = Self.clamp(
            d.object(forKey: Keys.wellnessPopupDuration) != nil ? d.double(forKey: Keys.wellnessPopupDuration) : WellnessPopupMetrics.defaultDuration,
            min: WellnessPopupMetrics.minDuration,
            max: WellnessPopupMetrics.maxDuration,
            fallback: WellnessPopupMetrics.defaultDuration
        )
        self.isCrunchPauseEnabled = d.object(forKey: Keys.isCrunchPauseEnabled) != nil ? d.bool(forKey: Keys.isCrunchPauseEnabled) : false
        self.tactileSoundDelightsEnabled = d.object(forKey: Keys.tactileSoundDelightsEnabled) != nil ? d.bool(forKey: Keys.tactileSoundDelightsEnabled) : true
        self.contextualCopyEnabled = d.object(forKey: Keys.contextualCopyEnabled) != nil ? d.bool(forKey: Keys.contextualCopyEnabled) : true
        if let rawChattiness = d.string(forKey: Keys.companionChattiness),
           let parsedChattiness = CompanionChattiness(rawValue: rawChattiness) {
            self.companionChattiness = parsedChattiness
        } else {
            self.companionChattiness = .balanced
        }
        if let rawTone = d.string(forKey: Keys.companionTone),
           let parsedTone = DialogueTone(rawValue: rawTone) {
            self.companionTone = parsedTone
        } else {
            self.companionTone = .gentle
        }
        self.mascotSoundsEnabled = d.object(forKey: Keys.mascotSoundsEnabled) != nil ? d.bool(forKey: Keys.mascotSoundsEnabled) : true
        self.squadModeEnabled = d.object(forKey: Keys.squadModeEnabled) != nil ? d.bool(forKey: Keys.squadModeEnabled) : false

        if let data = d.data(forKey: Keys.plannedBreaksData),
           let decoded = try? JSONDecoder().decode([PlannedBreak].self, from: data) {
            self.plannedBreaks = decoded
        } else {
            self.plannedBreaks = PlannedBreak.defaults
        }
    }
}
