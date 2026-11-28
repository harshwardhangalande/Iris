import Foundation

// MARK: - Dialogue Situation Tags (19 Contextual Triggers + Card Sample)
public enum DialogueSituation: String, Codable, CaseIterable, Sendable {
    case breakStart = "break_start"
    case breakComplete = "break_complete"
    case breakSkipped = "break_skipped"
    case breakSnoozed = "break_snoozed"
    case firstBreakOfDay = "first_break_of_day"
    case longContinuousWork = "long_continuous_work"
    case lateNight = "late_night"
    case returnAfterAbsence = "return_after_absence"
    case goalHit = "goal_hit"
    case streakMilestone = "streak_milestone"
    case restShieldUsed = "rest_shield_used"
    case meetingEnded = "meeting_ended"
    case tapPet = "tap_pet"
    case idleChatter = "idle_chatter"
    case wellnessPosture = "wellness_posture"
    case wellnessWater = "wellness_water"
    case wellnessBlink = "wellness_blink"
    case wellnessStretch = "wellness_stretch"
    case wellnessBreath = "wellness_breath"
    case sampleCard = "sample_card"

    public static func wellnessSituation(for kind: String) -> DialogueSituation? {
        switch kind {
        case "posture": return .wellnessPosture
        case "water": return .wellnessWater
        case "blink": return .wellnessBlink
        case "stretch": return .wellnessStretch
        case "breath": return .wellnessBreath
        default: return nil
        }
    }

    /// Key moments allow rare audio cues; routine popups stay strictly silent for animal cues.
    public var isMinorEvent: Bool {
        switch self {
        case .breakSkipped, .breakSnoozed, .firstBreakOfDay, .longContinuousWork, .lateNight, .meetingEnded, .idleChatter:
            return true
        case .breakStart, .breakComplete, .returnAfterAbsence, .goalHit, .streakMilestone, .restShieldUsed, .tapPet,
             .wellnessPosture, .wellnessWater, .wellnessBlink, .wellnessStretch, .wellnessBreath, .sampleCard:
            return false
        }
    }
}

// MARK: - Rarity, Tone & Chattiness
public enum DialogueRarity: String, Codable, CaseIterable, Sendable {
    case common
    case uncommon
    case rare

    public var weight: Int {
        switch self {
        case .common: return 10
        case .uncommon: return 4
        case .rare: return 1
        }
    }
}

public enum DialogueTone: String, Codable, CaseIterable, Identifiable, Sendable {
    case gentle
    case cheeky

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .gentle: return "Gentle"
        case .cheeky: return "Cheeky"
        }
    }

    public var description: String {
        switch self {
        case .gentle:
            return "Warm, encouraging companion lines only."
        case .cheeky:
            return "Unlocks dry wit, playful teasing, and deadpan quips alongside warm lines."
        }
    }

    public func allows(_ lineTone: DialogueTone) -> Bool {
        switch self {
        case .gentle: return lineTone == .gentle
        case .cheeky: return true
        }
    }
}

public enum CompanionChattiness: String, Codable, CaseIterable, Identifiable, Sendable {
    case quiet
    case balanced
    case chatty

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .quiet: return "Quiet"
        case .balanced: return "Balanced"
        case .chatty: return "Chatty"
        }
    }

    public var description: String {
        switch self {
        case .quiet:
            return "Companion speaks mainly on breaks, milestones, wellness reminders, and direct taps."
        case .balanced:
            return "Mixes quiet moments with occasional quips so silence stays refreshing."
        case .chatty:
            return "Full companion chatter across work starts, skips, snoozes, and popover opens."
        }
    }

    /// Probability [0.0, 1.0] that the companion speaks for a given situation.
    public func speakProbability(for situation: DialogueSituation) -> Double {
        switch self {
        case .quiet:
            switch situation {
            case .breakStart, .breakComplete, .goalHit, .streakMilestone, .restShieldUsed, .returnAfterAbsence, .tapPet,
                 .wellnessPosture, .wellnessWater, .wellnessBlink, .wellnessStretch, .wellnessBreath, .sampleCard:
                return 1.0
            case .breakSkipped, .breakSnoozed, .firstBreakOfDay, .longContinuousWork, .lateNight, .meetingEnded, .idleChatter:
                return 0.0
            }

        case .balanced:
            switch situation {
            case .breakStart, .breakComplete, .goalHit, .streakMilestone, .restShieldUsed, .returnAfterAbsence, .tapPet,
                 .wellnessPosture, .wellnessWater, .wellnessBlink, .wellnessStretch, .wellnessBreath, .sampleCard:
                return 1.0
            case .breakSkipped, .breakSnoozed, .firstBreakOfDay, .longContinuousWork, .lateNight, .meetingEnded:
                return 0.55
            case .idleChatter:
                return 0.35
            }

        case .chatty:
            switch situation {
            case .breakStart, .breakComplete, .goalHit, .streakMilestone, .restShieldUsed, .returnAfterAbsence, .tapPet,
                 .wellnessPosture, .wellnessWater, .wellnessBlink, .wellnessStretch, .wellnessBreath, .sampleCard:
                return 1.0
            case .breakSkipped, .breakSnoozed, .firstBreakOfDay, .longContinuousWork, .lateNight, .meetingEnded:
                return 0.90
            case .idleChatter:
                return 0.75
            }
        }
    }
}

// MARK: - JSON Condition & Entry Types
public enum DialogueTimeBucket: String, Codable, Sendable {
    case earlyMorning = "early_morning"
    case middayFlow = "midday_flow"
    case eveningWindDown = "evening_wind_down"
    case lateNightOwl = "late_night_owl"

    public static func current(date: Date = Date(), calendar: Calendar = .current) -> DialogueTimeBucket {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5...10: return .earlyMorning
        case 11...16: return .middayFlow
        case 17...21: return .eveningWindDown
        default: return .lateNightOwl
        }
    }
}

public struct DialogueCondition: Codable, Equatable, Sendable {
    public var timeBuckets: [DialogueTimeBucket]?
    public var minStreak: Int?
    public var maxStreak: Int?
    /// Calendar weekday numbers: 1 = Sunday ... 7 = Saturday
    public var weekdays: [Int]?
    public var minBreaksToday: Int?
    public var minContinuousMinutes: Int?
    public var minAbsenceDays: Int?
    public var skippedYesterday: Bool?
    public var minRelationshipLevel: Int?
    public var minMasteryTier: Int?
    public var requiresSquadMode: Bool?
    public var requiresStrictOff: Bool?

    public init(
        timeBuckets: [DialogueTimeBucket]? = nil,
        minStreak: Int? = nil,
        maxStreak: Int? = nil,
        weekdays: [Int]? = nil,
        minBreaksToday: Int? = nil,
        minContinuousMinutes: Int? = nil,
        minAbsenceDays: Int? = nil,
        skippedYesterday: Bool? = nil,
        minRelationshipLevel: Int? = nil,
        minMasteryTier: Int? = nil,
        requiresSquadMode: Bool? = nil,
        requiresStrictOff: Bool? = nil
    ) {
        self.timeBuckets = timeBuckets
        self.minStreak = minStreak
        self.maxStreak = maxStreak
        self.weekdays = weekdays
        self.minBreaksToday = minBreaksToday
        self.minContinuousMinutes = minContinuousMinutes
        self.minAbsenceDays = minAbsenceDays
        self.skippedYesterday = skippedYesterday
        self.minRelationshipLevel = minRelationshipLevel
        self.minMasteryTier = minMasteryTier
        self.requiresSquadMode = requiresSquadMode
        self.requiresStrictOff = requiresStrictOff
    }

    public func matches(context: DialogueContext) -> Bool {
        if let timeBuckets, !timeBuckets.isEmpty, !timeBuckets.contains(context.timeBucket) {
            return false
        }
        if let minStreak, context.streakDays < minStreak {
            return false
        }
        if let maxStreak, context.streakDays > maxStreak {
            return false
        }
        if let weekdays, !weekdays.isEmpty, !weekdays.contains(context.weekday) {
            return false
        }
        if let minBreaksToday, context.breaksToday < minBreaksToday {
            return false
        }
        if let minContinuousMinutes, context.continuousWorkMinutes < minContinuousMinutes {
            return false
        }
        if let minAbsenceDays, context.daysSinceLastOpen < minAbsenceDays {
            return false
        }
        if let skippedYesterday, context.skippedYesterday != skippedYesterday {
            return false
        }
        if let minRelationshipLevel, context.relationshipLevel < minRelationshipLevel {
            return false
        }
        if let minMasteryTier, context.masteryTier(for: context.character.specialty) < minMasteryTier {
            return false
        }
        if requiresSquadMode == true && !context.squadModeEnabled {
            return false
        }
        if requiresStrictOff == true && context.isStrictMode {
            return false
        }
        return true
    }
}

public struct DialogueLine: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let situation: DialogueSituation
    public let text: String
    public let rarity: DialogueRarity
    public let tone: DialogueTone
    public let conditions: DialogueCondition?

    public init(
        id: String,
        situation: DialogueSituation,
        text: String,
        rarity: DialogueRarity = .common,
        tone: DialogueTone = .gentle,
        conditions: DialogueCondition? = nil
    ) {
        self.id = id
        self.situation = situation
        self.text = text
        self.rarity = rarity
        self.tone = tone
        self.conditions = conditions
    }
}

public enum DialogueEmoteTag: String, Codable, Sendable {
    case idle
    case encouraging
    case celebrating
    case sleepy
}

public struct DialogueSceneStep: Codable, Equatable, Sendable {
    public let text: String
    public let emote: DialogueEmoteTag
    public let actionKind: String?
    public let delaySeconds: TimeInterval

    public init(text: String, emote: DialogueEmoteTag, actionKind: String? = nil, delaySeconds: TimeInterval) {
        self.text = text
        self.emote = emote
        self.actionKind = actionKind
        self.delaySeconds = delaySeconds
    }
}

public struct DialogueScene: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let situation: DialogueSituation
    public let rarity: DialogueRarity
    public let tone: DialogueTone
    public let conditions: DialogueCondition?
    public let steps: [DialogueSceneStep]

    public init(
        id: String,
        situation: DialogueSituation,
        rarity: DialogueRarity = .rare,
        tone: DialogueTone = .gentle,
        conditions: DialogueCondition? = nil,
        steps: [DialogueSceneStep]
    ) {
        self.id = id
        self.situation = situation
        self.rarity = rarity
        self.tone = tone
        self.conditions = conditions
        self.steps = steps
    }
}

public struct CharacterDialogueBank: Codable, Equatable, Sendable {
    public let character: String
    public let version: Int
    public let sampleCardLineKey: String
    public let specialty: SpecialtyDomain?
    public let specialtyBadgeTitle: String?
    public let specialtyTips: [SpecialtyTip]?
    public let lines: [DialogueLine]
    public let scenes: [DialogueScene]

    public init(
        character: String,
        version: Int,
        sampleCardLineKey: String,
        specialty: SpecialtyDomain? = nil,
        specialtyBadgeTitle: String? = nil,
        specialtyTips: [SpecialtyTip]? = nil,
        lines: [DialogueLine],
        scenes: [DialogueScene]
    ) {
        self.character = character
        self.version = version
        self.sampleCardLineKey = sampleCardLineKey
        self.specialty = specialty
        self.specialtyBadgeTitle = specialtyBadgeTitle
        self.specialtyTips = specialtyTips
        self.lines = lines
        self.scenes = scenes
    }
}

// MARK: - Context & Delivery Models
public struct DialogueContext: Sendable {
    public let character: MascotCharacter
    public let date: Date
    public let timeBucket: DialogueTimeBucket
    public let weekday: Int
    public let streakDays: Int
    public let breaksToday: Int
    public let dailyGoal: Int
    public let totalRests: Int
    public let continuousWorkMinutes: Int
    public let skippedYesterday: Bool
    public let daysSinceLastOpen: Int
    public let eyeScore: Int
    public let isStrictMode: Bool
    public let isSmartPauseActive: Bool
    public let tone: DialogueTone
    public let chattiness: CompanionChattiness
    public let contextualCopyEnabled: Bool
    public let squadModeEnabled: Bool
    public let masteryCounts: [SpecialtyDomain: Int]

    public func masteryTier(for domain: SpecialtyDomain) -> Int {
        SpecialtyMasteryStore.tier(forCount: masteryCounts[domain] ?? 0)
    }

    /// Ties companion relationship unlocks directly to existing Identity Ranks (zero extra tracking).
    public var relationshipLevel: Int {
        switch IrisIdentityRank.forLifetimeActions(totalRests) {
        case .mindfulStarter: return 1
        case .focusApprentice: return 2
        case .rhythmKeeper: return 3
        case .visionGuardian: return 4
        case .masterOfFlow: return 5
        }
    }

    public init(
        character: MascotCharacter,
        date: Date = Date(),
        calendar: Calendar = .current,
        streakDays: Int = 0,
        breaksToday: Int = 0,
        dailyGoal: Int = 8,
        totalRests: Int = 0,
        continuousWorkMinutes: Int = 0,
        skippedYesterday: Bool = false,
        daysSinceLastOpen: Int = 0,
        eyeScore: Int = 100,
        isStrictMode: Bool = false,
        isSmartPauseActive: Bool = false,
        tone: DialogueTone = .gentle,
        chattiness: CompanionChattiness = .balanced,
        contextualCopyEnabled: Bool = true,
        squadModeEnabled: Bool = false,
        masteryCounts: [SpecialtyDomain: Int] = [:]
    ) {
        self.character = character
        self.date = date
        self.timeBucket = DialogueTimeBucket.current(date: date, calendar: calendar)
        self.weekday = calendar.component(.weekday, from: date)
        self.streakDays = streakDays
        self.breaksToday = breaksToday
        self.dailyGoal = max(1, dailyGoal)
        self.totalRests = max(0, totalRests)
        self.continuousWorkMinutes = max(0, continuousWorkMinutes)
        self.skippedYesterday = skippedYesterday
        self.daysSinceLastOpen = max(0, daysSinceLastOpen)
        self.eyeScore = max(0, min(100, eyeScore))
        self.isStrictMode = isStrictMode
        self.isSmartPauseActive = isSmartPauseActive
        self.tone = tone
        self.chattiness = chattiness
        self.contextualCopyEnabled = contextualCopyEnabled
        self.squadModeEnabled = squadModeEnabled
        self.masteryCounts = masteryCounts
    }

    public static func live(
        character: MascotCharacter = AppSettings.shared.activeMascot,
        date: Date = Date()
    ) -> DialogueContext {
        let stats = StatsManager.shared
        let settings = AppSettings.shared
        return DialogueContext(
            character: character,
            date: date,
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: stats.currentStreakDays,
            breaksToday: stats.todayStats.breaksCompleted,
            dailyGoal: settings.dailyBreakGoal,
            totalRests: stats.lifetimeRestActionsCount,
            continuousWorkMinutes: stats.todayContinuousWorkMinutes,
            skippedYesterday: stats.didSkipBreakYesterday,
            daysSinceLastOpen: stats.daysSinceLastActiveDay,
            eyeScore: stats.todayStats.eyeScore,
            isStrictMode: settings.discipline == .strict,
            isSmartPauseActive: MeetingDetector.shared.isMeetingOrRecordingActive,
            tone: settings.companionTone,
            chattiness: settings.companionChattiness,
            contextualCopyEnabled: settings.contextualCopyEnabled,
            squadModeEnabled: settings.squadModeEnabled,
            masteryCounts: SpecialtyMasteryStore.shared.snapshotRawCounts()
        )
    }
}

public enum DialogueDelivery: Equatable, Sendable {
    case line(id: String, text: String, rarity: DialogueRarity)
    case scene(id: String, steps: [DialogueSceneStep])

    public var primaryText: String {
        switch self {
        case .line(_, let text, _): return text
        case .scene(_, let steps): return steps.first?.text ?? ""
        }
    }
}
