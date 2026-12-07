import Foundation

/// Identifies the exact destination tab, optional sub-view, and scroll/highlight anchor for a setting.
public struct SettingsSearchTarget: Equatable, Hashable {
    public let section: SettingsSidebarSection
    public let anchorID: String
    public let fallbackAnchorID: String?
    public let statsSubTab: StatsSubTab?
    public let customizeBreakScreen: Bool?

    public init(
        section: SettingsSidebarSection,
        anchorID: String,
        fallbackAnchorID: String? = nil,
        statsSubTab: StatsSubTab? = nil,
        customizeBreakScreen: Bool? = nil
    ) {
        self.section = section
        self.anchorID = anchorID
        self.fallbackAnchorID = fallbackAnchorID
        self.statsSubTab = statsSubTab
        self.customizeBreakScreen = customizeBreakScreen
    }

    /// Resolves conditional sub-controls to their parent container card if currently hidden.
    public func resolvedAnchorID(using availability: SettingsSearchAvailability) -> String {
        if anchorID == "customize.ambientBackground", availability.breakStyle != "liquidGlass" {
            return fallbackAnchorID ?? anchorID
        }
        if anchorID == "customize.texture", availability.breakStyle != "splitScreen" {
            return fallbackAnchorID ?? anchorID
        }
        if (anchorID == "screenBreaks.edgeGlowLeadTime" || anchorID == "screenBreaks.edgeGlowPreview"),
           !availability.screenEdgeGlowEnabled {
            return fallbackAnchorID ?? anchorID
        }
        if anchorID.hasPrefix("sounds."),
           anchorID != "sounds.enableChimes",
           anchorID != "sounds.trackpadHaptics",
           !availability.soundEnabled {
            return fallbackAnchorID ?? anchorID
        }
        return anchorID
    }
}

/// Snapshot of conditional toggles that determine whether nested controls are currently mounted.
public struct SettingsSearchAvailability: Equatable {
    public let soundEnabled: Bool
    public let screenEdgeGlowEnabled: Bool
    public let breakStyle: String

    public init(
        soundEnabled: Bool,
        screenEdgeGlowEnabled: Bool,
        breakStyle: String
    ) {
        self.soundEnabled = soundEnabled
        self.screenEdgeGlowEnabled = screenEdgeGlowEnabled
        self.breakStyle = breakStyle
    }

    public static func from(settings: AppSettings) -> SettingsSearchAvailability {
        SettingsSearchAvailability(
            soundEnabled: settings.soundEnabled,
            screenEdgeGlowEnabled: settings.screenEdgeGlowEnabled,
            breakStyle: settings.breakStyle
        )
    }
}

/// A single searchable option, toggle, picker, or card in Iris Settings.
public struct SettingsSearchItem: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let keywords: [String]
    public let target: SettingsSearchTarget

    public init(
        id: String,
        title: String,
        subtitle: String,
        keywords: [String],
        target: SettingsSearchTarget
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.keywords = keywords
        self.target = target
    }
}

/// Search matches grouped under a single Settings sidebar section.
public struct SettingsSearchGroup: Identifiable, Equatable {
    public let section: SettingsSidebarSection
    public let items: [SettingsSearchItem]

    public var id: SettingsSidebarSection { section }

    public init(section: SettingsSidebarSection, items: [SettingsSearchItem]) {
        self.section = section
        self.items = items
    }
}

/// Pure, in-memory catalog and relevance-ranking search engine for Iris Settings.
public enum SettingsSearchIndex {
    public static let allItems: [SettingsSearchItem] = [
        // MARK: - General
        SettingsSearchItem(
            id: "general.colorTheme",
            title: "Color Theme",
            subtitle: "Biophilic Sage, Indigo & Apricot, Matcha & Iris",
            keywords: ["theme", "palette", "colors", "sage", "indigo", "matcha", "emerald", "apricot", "appearance", "look"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.colorTheme")
        ),
        SettingsSearchItem(
            id: "general.statsFlankLayout",
            title: "Popover Living Iris Flank Layout",
            subtitle: "Menu bar popover ring stats flanking style",
            keywords: ["popover", "living iris", "flank", "layout", "breakdown", "sparkline", "legend", "minimal", "gauge"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.statsFlankLayout")
        ),
        SettingsSearchItem(
            id: "general.restShields",
            title: "Rest Shields (Streak Protection)",
            subtitle: "Habit Psychology & Rest Shields",
            keywords: ["streak", "shield", "protection", "habit", "psychology", "save streak"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.restShields")
        ),
        SettingsSearchItem(
            id: "general.crunchPause",
            title: "Crunch / Weekend Pause Mode",
            subtitle: "Preserve streak on scheduled off-days or weekends",
            keywords: ["crunch", "weekend", "pause", "off-days", "streak", "sprint", "vacation"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.crunchPause")
        ),
        SettingsSearchItem(
            id: "general.hideMenuBarTimer",
            title: "Hide timer next to menu bar icon",
            subtitle: "Menu Bar & Startup",
            keywords: ["menu bar", "menubar", "timer", "countdown", "icon", "status bar", "hide"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.hideMenuBarTimer")
        ),
        SettingsSearchItem(
            id: "general.startAtLogin",
            title: "Start Iris at login",
            subtitle: "Automatically launch Iris when you log in",
            keywords: ["login", "startup", "launch", "boot", "autostart", "open at login", "mac"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.startAtLogin")
        ),
        SettingsSearchItem(
            id: "general.autoStartOnLaunch",
            title: "Automatically start counter on launch",
            subtitle: "Begin 20-minute countdown immediately at launch",
            keywords: ["auto start", "autostart", "counter", "launch", "20 minute", "countdown"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.autoStartOnLaunch")
        ),
        SettingsSearchItem(
            id: "general.disciplineMode",
            title: "Discipline Mode",
            subtitle: "Gentle, Firm, or Strict break control",
            keywords: ["discipline", "gentle", "firm", "strict", "enforcement", "hold to skip", "mode"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.disciplineMode")
        ),
        SettingsSearchItem(
            id: "general.snoozeLimit",
            title: "Max snoozes allowed per day",
            subtitle: "Snooze Limits",
            keywords: ["snooze", "limit", "daily", "quota", "delay", "5m"],
            target: SettingsSearchTarget(section: .general, anchorID: "general.snoozeLimit")
        ),

        // MARK: - Screen Breaks (Main)
        SettingsSearchItem(
            id: "screenBreaks.shortBreakInterval",
            title: "Show breaks after",
            subtitle: "Short break interval (20 min, 25 min, 30 min, Custom)",
            keywords: ["20-20-20", "interval", "cadence", "frequency", "every", "hours", "minutes", "work time", "schedule"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.shortBreakInterval", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.shortBreakDuration",
            title: "Break duration",
            subtitle: "Short break length (15s to 2m)",
            keywords: ["duration", "length", "seconds", "20s", "short break", "rest time", "how long"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.shortBreakDuration", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.customizeBreakScreen",
            title: "Customize break screen",
            subtitle: "Background style, textures & ambient visuals",
            keywords: ["customize", "break screen", "appearance", "visuals", "overlay", "background"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.customizeBreakScreen", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.longBreaks",
            title: "Long breaks",
            subtitle: "Coffee break cadence & duration",
            keywords: ["long break", "coffee", "extended", "deep rest", "cadence"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.longBreaks", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.pauseMedia",
            title: "Pause background media on break",
            subtitle: "Pause YouTube, video players & music during Look Away",
            keywords: ["pause", "media", "youtube", "spotify", "music", "video", "playback", "resume"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.pauseMedia", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.autoMuteVideo",
            title: "Auto-mute sound when video is playing",
            subtitle: "Silence break chimes & reminder audio during video playback",
            keywords: ["mute", "sound", "video", "movie", "stream", "silent", "chimes"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.autoMuteVideo", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.edgeGlowEnabled",
            title: "Screen edge glow warning",
            subtitle: "Pulse an ambient cyan glow around display edges",
            keywords: ["glow", "edge", "border", "warning", "cyan", "pulse", "pre-break", "notice"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.edgeGlowEnabled", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.edgeGlowLeadTime",
            title: "Warning lead time",
            subtitle: "Screen Edge Glow Warning (5s to 2m before break)",
            keywords: ["lead time", "glow", "seconds before", "warning", "ahead", "border"],
            target: SettingsSearchTarget(
                section: .screenBreaks,
                anchorID: "screenBreaks.edgeGlowLeadTime",
                fallbackAnchorID: "screenBreaks.edgeGlowEnabled",
                customizeBreakScreen: false
            )
        ),
        SettingsSearchItem(
            id: "screenBreaks.edgeGlowPreview",
            title: "Preview border glow",
            subtitle: "Test ambient edge glow on your display",
            keywords: ["preview", "test", "glow", "edge", "border"],
            target: SettingsSearchTarget(
                section: .screenBreaks,
                anchorID: "screenBreaks.edgeGlowPreview",
                fallbackAnchorID: "screenBreaks.edgeGlowEnabled",
                customizeBreakScreen: false
            )
        ),
        SettingsSearchItem(
            id: "screenBreaks.enforcement",
            title: "Break enforcement",
            subtitle: "Casual, Balanced, or Hardcore",
            keywords: ["enforcement", "casual", "balanced", "hardcore", "strict", "discipline", "no skips"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.enforcement", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.snoozesAllowed",
            title: "Snoozes allowed per day",
            subtitle: "Break enforcement daily snooze quota",
            keywords: ["snooze", "daily", "limit", "allowed", "stepper", "count"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.snoozesAllowed", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.doubleEscape",
            title: "Double escape action on break screen",
            subtitle: "More · Snooze 5m, Skip break, or Do nothing",
            keywords: ["escape", "esc", "double", "keyboard", "shortcut", "key", "snooze", "skip"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.doubleEscape", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.endBreakEarly",
            title: "Let me \"End break\" early if nearly done",
            subtitle: "More · Early finish button on break overlay",
            keywords: ["end early", "early", "finish", "nearly done", "button", "end break"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.endBreakEarly", customizeBreakScreen: false)
        ),
        SettingsSearchItem(
            id: "screenBreaks.breathingGuide",
            title: "Show guided breathing & focus halo on breaks",
            subtitle: "More · Breathing cue on full-screen overlay",
            keywords: ["breathing", "halo", "focus", "inhale", "exhale", "guided", "relax"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "screenBreaks.breathingGuide", customizeBreakScreen: false)
        ),

        // MARK: - Screen Breaks (Customize Sub-view)
        SettingsSearchItem(
            id: "customize.previewBreak",
            title: "Show Preview (Break Screen)",
            subtitle: "Customize Break Screen",
            keywords: ["preview", "test break", "demo", "break overlay", "show preview"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "customize.previewBreak", customizeBreakScreen: true)
        ),
        SettingsSearchItem(
            id: "customize.backgroundStyle",
            title: "Background Style",
            subtitle: "Customize Break Screen · Split the screen or Apple Liquid Glass",
            keywords: ["break style", "split screen", "liquid glass", "wallpaper", "appearance"],
            target: SettingsSearchTarget(section: .screenBreaks, anchorID: "customize.backgroundStyle", customizeBreakScreen: true)
        ),
        SettingsSearchItem(
            id: "customize.ambientBackground",
            title: "Ambient Background",
            subtitle: "Customize Break Screen · Liquid Glass, Aurora, Waves, Fireflies, Minimal",
            keywords: ["ambient", "aurora", "waves", "fireflies", "minimal", "liquid glass", "shader", "background"],
            target: SettingsSearchTarget(
                section: .screenBreaks,
                anchorID: "customize.ambientBackground",
                fallbackAnchorID: "customize.backgroundStyle",
                customizeBreakScreen: true
            )
        ),
        SettingsSearchItem(
            id: "customize.texture",
            title: "Texture",
            subtitle: "Customize Break Screen · Linen, Leather, Cutting Mat, Brushed Metal",
            keywords: ["texture", "linen", "leather", "cutting mat", "brushed metal", "material", "tan", "green", "purple"],
            target: SettingsSearchTarget(
                section: .screenBreaks,
                anchorID: "customize.texture",
                fallbackAnchorID: "customize.backgroundStyle",
                customizeBreakScreen: true
            )
        ),

        // MARK: - Planned Breaks
        SettingsSearchItem(
            id: "plannedBreaks.scheduled",
            title: "Scheduled Breaks",
            subtitle: "Daily recurring breaks by time & weekday",
            keywords: ["planned", "scheduled", "lunch", "gym", "calendar", "time", "repeat", "recurring", "days", "edit"],
            target: SettingsSearchTarget(section: .plannedBreaks, anchorID: "plannedBreaks.scheduled")
        ),
        SettingsSearchItem(
            id: "plannedBreaks.addBreak",
            title: "+ Add Planned Break",
            subtitle: "Create a custom fixed-time daily break",
            keywords: ["add", "new", "create", "planned break", "custom", "lunch", "walk"],
            target: SettingsSearchTarget(
                section: .plannedBreaks,
                anchorID: "plannedBreaks.addBreak",
                fallbackAnchorID: "plannedBreaks.scheduled"
            )
        ),

        // MARK: - Smart Pause
        SettingsSearchItem(
            id: "smartPause.cameraMic",
            title: "Pause breaks when Camera or Mic is in use",
            subtitle: "Auto-detect Zoom, Teams, Google Meet, FaceTime, Webex, Slack",
            keywords: ["camera", "mic", "microphone", "zoom", "teams", "google meet", "facetime", "webex", "slack", "call", "meeting"],
            target: SettingsSearchTarget(section: .smartPause, anchorID: "smartPause.cameraMic")
        ),
        SettingsSearchItem(
            id: "smartPause.screenShare",
            title: "Pause breaks during Screen Sharing or Recording",
            subtitle: "Suppress full-screen breaks for OBS, QuickTime & meetings",
            keywords: ["screen share", "screen sharing", "recording", "obs", "quicktime", "present", "presentation"],
            target: SettingsSearchTarget(section: .smartPause, anchorID: "smartPause.screenShare")
        ),
        SettingsSearchItem(
            id: "smartPause.pauseMedia",
            title: "Pause background media during breaks",
            subtitle: "Background Media Control",
            keywords: ["pause", "media", "youtube", "audio", "video", "spotify", "resume", "playback"],
            target: SettingsSearchTarget(section: .smartPause, anchorID: "smartPause.pauseMedia")
        ),
        SettingsSearchItem(
            id: "smartPause.autoMuteSound",
            title: "Auto-mute sound when video is playing",
            subtitle: "Silence chimes when IINA, VLC, QuickTime, YouTube or Netflix plays",
            keywords: ["mute", "sound", "video", "iina", "vlc", "quicktime", "youtube", "netflix", "movie"],
            target: SettingsSearchTarget(section: .smartPause, anchorID: "smartPause.autoMuteSound")
        ),
        SettingsSearchItem(
            id: "smartPause.autoMuteAudioOnBreak",
            title: "Auto-mute video audio during breaks",
            subtitle: "Mute system/video output during 20s breaks and restore after",
            keywords: ["mute audio", "video audio", "speaker", "volume", "restore", "20s"],
            target: SettingsSearchTarget(section: .smartPause, anchorID: "smartPause.autoMuteAudioOnBreak")
        ),

        // MARK: - Wellness Reminders
        SettingsSearchItem(
            id: "wellness.animationStyle",
            title: "Reminder Animation Style",
            subtitle: "Choose Glass Pill or Glass Orb reminders",
            keywords: ["glass pill", "glass orb", "pill", "orb", "animation", "style", "popup"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.animationStyle")
        ),
        SettingsSearchItem(
            id: "wellness.holdToConfirm",
            title: "Hold to confirm",
            subtitle: "Press & hold confirm button on Glass Pill",
            keywords: ["hold", "confirm", "long press", "button", "glass pill"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.holdToConfirm")
        ),
        SettingsSearchItem(
            id: "wellness.orbColorPreset",
            title: "Glass Pill & Orb palette",
            subtitle: "Match Iris color theme or Reference palette",
            keywords: ["palette", "preset", "orb", "pill", "color", "reference", "theme"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.orbColorPreset")
        ),
        SettingsSearchItem(
            id: "wellness.orbPopHaptic",
            title: "Orb pop haptic tick",
            subtitle: "Subtle trackpad tick as orb pops in",
            keywords: ["orb", "pop", "haptic", "tick", "trackpad"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.orbPopHaptic")
        ),
        SettingsSearchItem(
            id: "wellness.popupSize",
            title: "Popup size",
            subtitle: "Small, Medium, Large preset & scale slider",
            keywords: ["popup size", "size", "scale", "small", "medium", "large", "slider"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.popupSize")
        ),
        SettingsSearchItem(
            id: "wellness.onScreenTime",
            title: "On-screen time",
            subtitle: "How long reminder popups stay before closing (1s–30s)",
            keywords: ["on-screen", "duration", "timeout", "dismiss", "hover", "seconds"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.onScreenTime")
        ),
        SettingsSearchItem(
            id: "wellness.motionPreview",
            title: "SwiftUI Motion & Animation Preview",
            subtitle: "Interactive preview of Blink, Water, Posture, Breath & Stretch",
            keywords: ["motion", "animation", "preview", "chevrons", "canvas", "vectors"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.motionPreview")
        ),
        SettingsSearchItem(
            id: "wellness.water",
            title: "Hydration: Drink Water",
            subtitle: "Enable toggle & reminder interval",
            keywords: ["water", "drink", "hydrate", "hydration", "interval"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.water")
        ),
        SettingsSearchItem(
            id: "wellness.posture",
            title: "Posture: Stretch & Align",
            subtitle: "Enable toggle & reminder interval",
            keywords: ["posture", "spine", "back", "ergonomics", "slouch", "align"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.posture")
        ),
        SettingsSearchItem(
            id: "wellness.blink",
            title: "Vision: Blink & Rest Eyes",
            subtitle: "Enable toggle & reminder interval",
            keywords: ["blink", "dry eyes", "vision", "eyes", "tears"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.blink")
        ),
        SettingsSearchItem(
            id: "wellness.stretch",
            title: "Stand & Move: Full Body Stretch",
            subtitle: "Enable toggle & reminder interval",
            keywords: ["stand", "move", "stretch", "exercise", "mobility", "desk"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.stretch")
        ),
        SettingsSearchItem(
            id: "wellness.breath",
            title: "Breath & Mind: Deep Breathing",
            subtitle: "Enable toggle & reminder interval",
            keywords: ["breath", "breathing", "deep breath", "mind", "calm", "stress", "meditate"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.breath")
        ),
        SettingsSearchItem(
            id: "wellness.popupPosition",
            title: "Popup Screen Position",
            subtitle: "Vertical, horizontal placement & reset to default",
            keywords: ["position", "placement", "vertical", "horizontal", "notch", "corner", "top", "reset"],
            target: SettingsSearchTarget(section: .wellness, anchorID: "wellness.popupPosition")
        ),

        // MARK: - Stats
        SettingsSearchItem(
            id: "stats.todayScore",
            title: "Today's Eye Health Score",
            subtitle: "Stats → Today · Living Iris, Streak & Daily Goal",
            keywords: ["today", "score", "eye health", "streak", "goal", "living iris", "ring key"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.todayScore", statsSubTab: .today)
        ),
        SettingsSearchItem(
            id: "stats.todayLedger",
            title: "Today's Activity & Penalty Ledger",
            subtitle: "Stats → Today · Screen time, skips, snoozes & bonuses",
            keywords: ["ledger", "activity", "screen time", "skips", "snoozes", "overtime", "penalties", "today"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.todayLedger", statsSubTab: .today)
        ),
        SettingsSearchItem(
            id: "stats.resetToday",
            title: "Reset Today's Score",
            subtitle: "Stats → Today · Clear today's stats back to 100%",
            keywords: ["reset", "clear", "today", "100%", "score"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.resetToday", statsSubTab: .today)
        ),
        SettingsSearchItem(
            id: "stats.resetAll",
            title: "Reset All Scores & History",
            subtitle: "Stats → Today · Permanently erase all tracked stats",
            keywords: ["reset all", "erase", "delete", "clear history", "wipe", "data"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.resetAll", statsSubTab: .today)
        ),
        SettingsSearchItem(
            id: "stats.overallScore",
            title: "Overall Eye Health Score",
            subtitle: "Stats → Overall Score · Cumulative multi-day benchmark",
            keywords: ["overall", "all-time", "cumulative", "average", "lifetime"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.overallScore", statsSubTab: .overall)
        ),
        SettingsSearchItem(
            id: "stats.overallSummary",
            title: "All-Time Health & Activity Summary",
            subtitle: "Stats → Overall Score · Cumulative screen time & breaks",
            keywords: ["all-time", "summary", "days tracked", "total breaks", "cumulative"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.overallSummary", statsSubTab: .overall)
        ),
        SettingsSearchItem(
            id: "stats.monthlyReport",
            title: "Month Selection & Overview",
            subtitle: "Stats → Month's Report · Calendar & monthly compliance",
            keywords: ["month", "monthly", "report", "calendar", "daily breakdown", "history"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.monthlyReport", statsSubTab: .monthly)
        ),
        SettingsSearchItem(
            id: "stats.monthlyDiagnostics",
            title: "Monthly Testing & Diagnostics",
            subtitle: "Stats → Month's Report · Generate sample month history",
            keywords: ["sample", "generate", "diagnostics", "test data", "seed", "month"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.monthlyDiagnostics", statsSubTab: .monthly)
        ),
        SettingsSearchItem(
            id: "stats.scoringRules",
            title: "Score Calculation & Penalty Rules",
            subtitle: "Stats → Today · Points for skips, snoozes & strain",
            keywords: ["rules", "formula", "penalty", "points", "-5", "-4", "-2", "+3", "strain", "calculation"],
            target: SettingsSearchTarget(section: .stats, anchorID: "stats.scoringRules", statsSubTab: .today)
        ),

        // MARK: - Lock Screen
        SettingsSearchItem(
            id: "lockScreen.widgetEnabled",
            title: "Show break status on the lock screen",
            subtitle: "Lock Screen Options · Live countdown pill",
            keywords: ["lock screen", "widget", "pill", "countdown", "mac locked"],
            target: SettingsSearchTarget(section: .lockScreen, anchorID: "lockScreen.widgetEnabled")
        ),
        SettingsSearchItem(
            id: "lockScreen.liquidGlass",
            title: "Liquid Glass effect",
            subtitle: "Lock Screen Options · Frosted glass pill styling",
            keywords: ["liquid glass", "blur", "frosted", "translucent", "lock screen"],
            target: SettingsSearchTarget(section: .lockScreen, anchorID: "lockScreen.liquidGlass")
        ),
        SettingsSearchItem(
            id: "lockScreen.overScreenSaver",
            title: "Show over screen saver",
            subtitle: "Lock Screen Options",
            keywords: ["screen saver", "screensaver", "overlay", "lock screen"],
            target: SettingsSearchTarget(section: .lockScreen, anchorID: "lockScreen.overScreenSaver")
        ),
        SettingsSearchItem(
            id: "lockScreen.verticalOffset",
            title: "Vertical offset",
            subtitle: "Lock Screen Options · Adjust pill vertical height",
            keywords: ["vertical", "offset", "position", "height", "up", "down", "move"],
            target: SettingsSearchTarget(section: .lockScreen, anchorID: "lockScreen.verticalOffset")
        ),
        SettingsSearchItem(
            id: "lockScreen.testPreview",
            title: "Test Lock Screen Pill Now",
            subtitle: "Lock Screen Options · Preview floating lock pill",
            keywords: ["test", "preview", "pill", "lock screen", "simulate"],
            target: SettingsSearchTarget(section: .lockScreen, anchorID: "lockScreen.testPreview")
        ),

        // MARK: - Sounds
        SettingsSearchItem(
            id: "sounds.enableChimes",
            title: "Enable Sound Chimes",
            subtitle: "Chime Settings · Master audio switch",
            keywords: ["sound", "chime", "audio", "effects", "mute", "toggle"],
            target: SettingsSearchTarget(section: .sounds, anchorID: "sounds.enableChimes")
        ),
        SettingsSearchItem(
            id: "sounds.autoMuteVideo",
            title: "Auto-mute sound when video is playing",
            subtitle: "Chime Settings · Silence alerts during movies & videos",
            keywords: ["auto-mute", "mute", "video", "youtube", "netflix", "iina", "vlc", "quicktime"],
            target: SettingsSearchTarget(
                section: .sounds,
                anchorID: "sounds.autoMuteVideo",
                fallbackAnchorID: "sounds.enableChimes"
            )
        ),
        SettingsSearchItem(
            id: "sounds.startEndChimes",
            title: "Play Sound When Break Starts / Ends",
            subtitle: "Chime Settings · Start & completion chimes",
            keywords: ["break starts", "break ends", "start sound", "end sound", "chime"],
            target: SettingsSearchTarget(
                section: .sounds,
                anchorID: "sounds.startEndChimes",
                fallbackAnchorID: "sounds.enableChimes"
            )
        ),
        SettingsSearchItem(
            id: "sounds.tactileDelights",
            title: "Tactile tap & micro-win chimes",
            subtitle: "Chime Settings · Soft interaction confirmation sounds",
            keywords: ["tactile", "micro-win", "tap", "delight", "chimes", "click sound"],
            target: SettingsSearchTarget(
                section: .sounds,
                anchorID: "sounds.tactileDelights",
                fallbackAnchorID: "sounds.enableChimes"
            )
        ),
        SettingsSearchItem(
            id: "sounds.soundTheme",
            title: "Sound Theme",
            subtitle: "Gentle Bell, Bubbles, Flute, Harp, Piano, Twinkle, Whoosh",
            keywords: ["bell", "bubbles", "flute", "harp", "piano", "twinkle", "whoosh", "iris classic", "melody", "tone"],
            target: SettingsSearchTarget(
                section: .sounds,
                anchorID: "sounds.soundTheme",
                fallbackAnchorID: "sounds.enableChimes"
            )
        ),
        SettingsSearchItem(
            id: "sounds.volume",
            title: "Volume",
            subtitle: "Chime Settings · Chime loudness slider",
            keywords: ["volume", "loudness", "level", "slider", "quiet", "louder"],
            target: SettingsSearchTarget(
                section: .sounds,
                anchorID: "sounds.volume",
                fallbackAnchorID: "sounds.enableChimes"
            )
        ),
        SettingsSearchItem(
            id: "sounds.trackpadHaptics",
            title: "Enable Trackpad Haptics",
            subtitle: "Force Touch Trackpad Haptics · Tactile test buttons",
            keywords: ["haptic", "haptics", "force touch", "trackpad", "tactile", "vibration", "pulse", "click tap"],
            target: SettingsSearchTarget(section: .sounds, anchorID: "sounds.trackpadHaptics")
        ),

        // MARK: - About
        SettingsSearchItem(
            id: "about.links",
            title: "About Iris & Community Links",
            subtitle: "Version, Website, GitHub, Discussions & Support",
            keywords: ["about", "version", "website", "github", "discussions", "discord", "coffee", "license"],
            target: SettingsSearchTarget(section: .about, anchorID: "about.links")
        ),
        SettingsSearchItem(
            id: "about.replayTour",
            title: "Replay welcome tour",
            subtitle: "About · Re-run onboarding & welcome walkthrough",
            keywords: ["replay", "welcome", "tour", "onboarding", "intro", "walkthrough", "setup"],
            target: SettingsSearchTarget(section: .about, anchorID: "about.replayTour")
        )
    ]

    /// Normalizes text for case- and diacritic-insensitive matching.
    public static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Splits a query string into normalized whitespace-separated search tokens.
    public static func queryTokens(for query: String) -> [String] {
        normalize(query)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Returns grouped and relevance-ranked matching settings for the given query.
    /// When `query` is empty/whitespace, returns every item grouped in sidebar section order.
    public static func searchGroups(query: String) -> [SettingsSearchGroup] {
        let normalizedQuery = normalize(query)
        let tokens = queryTokens(for: query)

        guard !tokens.isEmpty else {
            return groupBySidebarOrder(allItems)
        }

        var scoredBySection: [SettingsSidebarSection: [(item: SettingsSearchItem, score: Int, index: Int)]] = [:]

        for (index, item) in allItems.enumerated() {
            if let itemScore = matchScore(item: item, normalizedQuery: normalizedQuery, tokens: tokens) {
                scoredBySection[item.target.section, default: []].append((item, itemScore, index))
            }
        }

        // Preserve logical sidebar ordering while ranking items by relevance within each section.
        return SettingsSidebarSection.allCases.compactMap { section in
            guard let bucket = scoredBySection[section], !bucket.isEmpty else { return nil }
            let sorted = bucket.sorted { lhs, rhs in
                if lhs.score != rhs.score {
                    return lhs.score > rhs.score
                }
                return lhs.index < rhs.index
            }
            return SettingsSearchGroup(section: section, items: sorted.map(\.item))
        }
    }

    /// Flattens grouped search results into sequential order for keyboard navigation.
    public static func flattenedItems(from groups: [SettingsSearchGroup]) -> [SettingsSearchItem] {
        groups.flatMap(\.items)
    }

    private static func groupBySidebarOrder(_ items: [SettingsSearchItem]) -> [SettingsSearchGroup] {
        let grouped = Dictionary(grouping: items, by: { $0.target.section })
        return SettingsSidebarSection.allCases.compactMap { section in
            guard let sectionItems = grouped[section], !sectionItems.isEmpty else { return nil }
            return SettingsSearchGroup(section: section, items: sectionItems)
        }
    }

    private static func matchScore(item: SettingsSearchItem, normalizedQuery: String, tokens: [String]) -> Int? {
        let normTitle = normalize(item.title)
        let normSubtitle = normalize(item.subtitle)
        let normSection = normalize(item.target.section.rawValue)
        let normKeywords = item.keywords.map(normalize)
        let titleWords = normTitle.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)

        var totalScore = 0

        if normTitle == normalizedQuery {
            totalScore += 150
        } else if normTitle.hasPrefix(normalizedQuery) {
            totalScore += 95
        } else if normTitle.contains(normalizedQuery) {
            totalScore += 65
        }

        for token in tokens {
            var tokenBest = 0

            if normTitle == token {
                tokenBest = max(tokenBest, 80)
            } else if titleWords.contains(where: { $0.hasPrefix(token) }) {
                tokenBest = max(tokenBest, 60)
            } else if normTitle.contains(token) {
                tokenBest = max(tokenBest, 45)
            }

            if normSubtitle.contains(token) {
                tokenBest = max(tokenBest, 28)
            }

            if normKeywords.contains(where: { $0 == token }) {
                tokenBest = max(tokenBest, 34)
            } else if normKeywords.contains(where: { $0.hasPrefix(token) }) {
                tokenBest = max(tokenBest, 24)
            } else if normKeywords.contains(where: { $0.contains(token) }) {
                tokenBest = max(tokenBest, 18)
            }

            if normSection.contains(token) {
                tokenBest = max(tokenBest, 14)
            }

            guard tokenBest > 0 else { return nil }
            totalScore += tokenBest
        }

        return totalScore
    }
}
