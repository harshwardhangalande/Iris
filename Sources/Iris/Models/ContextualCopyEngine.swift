import Foundation

/// Facade connecting Iris UI surfaces and notifications to the data-driven `DialogueEngine`.
/// Preserves existing method signatures while delegating all personality copy to offline JSON banks.
public final class ContextualCopyEngine {
    public static let shared = ContextualCopyEngine()

    public enum TimeBucket {
        case earlyMorning    // 05:00 - 10:59
        case middayFlow      // 11:00 - 16:59
        case eveningWindDown // 17:00 - 21:59
        case lateNightOwl    // 22:00 - 04:59

        public static func current(date: Date = Date()) -> TimeBucket {
            switch DialogueTimeBucket.current(date: date, calendar: POSIXDateFormatters.gregorianCalendar) {
            case .earlyMorning: return .earlyMorning
            case .middayFlow: return .middayFlow
            case .eveningWindDown: return .eveningWindDown
            case .lateNightOwl: return .lateNightOwl
            }
        }
    }

    private init() {}

    // MARK: - 1. Wellness Popup Contextual Microcopy (< ~70 chars)
    public func wellnessHeadline(
        kind: String,
        character: MascotCharacter,
        date: Date = Date(),
        continuousWorkMinutes: Int = 0
    ) -> String {
        guard AppSettings.shared.contextualCopyEnabled, AppSettings.shared.companionEnabled else {
            return defaultWellnessHeadline(kind: kind)
        }
        guard let situation = DialogueSituation.wellnessSituation(for: kind) else {
            return defaultWellnessHeadline(kind: kind)
        }
        var ctx = DialogueContext.live(character: character, date: date)
        if continuousWorkMinutes > 0 && continuousWorkMinutes != ctx.continuousWorkMinutes {
            ctx = DialogueContext(
                character: character,
                date: date,
                calendar: POSIXDateFormatters.gregorianCalendar,
                streakDays: ctx.streakDays,
                breaksToday: ctx.breaksToday,
                dailyGoal: ctx.dailyGoal,
                totalRests: ctx.totalRests,
                continuousWorkMinutes: continuousWorkMinutes,
                skippedYesterday: ctx.skippedYesterday,
                daysSinceLastOpen: ctx.daysSinceLastOpen,
                eyeScore: ctx.eyeScore,
                isStrictMode: ctx.isStrictMode,
                isSmartPauseActive: false, // Previews or scheduled popups already respect WellnessManager guards
                tone: ctx.tone,
                chattiness: ctx.chattiness,
                contextualCopyEnabled: ctx.contextualCopyEnabled
            )
        }

        if let text = DialogueEngine.shared.deliverLine(situation: situation, context: ctx, forceSpeak: true) {
            return text
        }
        return defaultWellnessHeadline(kind: kind)
    }

    public func defaultWellnessHeadline(kind: String) -> String {
        switch kind {
        case "water": return "Drink some water"
        case "posture": return "Relax your shoulders"
        case "blink": return "Blink your eyes"
        case "stretch": return "Stand and stretch"
        case "breath": return "Take a deep breath"
        default: return "Mindful pause"
        }
    }

    // MARK: - 2. Frictionless "2-Second Tiny Win" Micro-Action Labels
    public func tinyActionLabel(kind: String) -> String {
        WellnessPopupCategorySpec.forKind(kind).actionVerb
    }

    // MARK: - 3. Full Break Overlay Guidance (<= 2 Lines)
    public func breakGuidance(
        for breakType: BreakType,
        character: MascotCharacter,
        continuousWorkMinutes: Int,
        streakDays: Int,
        date: Date = Date()
    ) -> String {
        guard AppSettings.shared.contextualCopyEnabled, AppSettings.shared.companionEnabled else {
            return breakType.randomGuidanceMessage()
        }

        let stats = StatsManager.shared
        let settings = AppSettings.shared
        let ctx = DialogueContext(
            character: character,
            date: date,
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: streakDays,
            breaksToday: stats.todayStats.breaksCompleted,
            dailyGoal: settings.dailyBreakGoal,
            totalRests: stats.lifetimeRestActionsCount,
            continuousWorkMinutes: continuousWorkMinutes,
            skippedYesterday: stats.didSkipBreakYesterday,
            daysSinceLastOpen: stats.daysSinceLastActiveDay,
            eyeScore: stats.todayStats.eyeScore,
            isStrictMode: settings.discipline == .strict,
            isSmartPauseActive: false,
            tone: settings.companionTone,
            chattiness: settings.companionChattiness,
            contextualCopyEnabled: settings.contextualCopyEnabled
        )

        if case .custom(_, let title) = breakType {
            let effectiveChar = DialogueEngine.shared.resolvedCustomBreakCharacter(
                breakTitle: title,
                homeCharacter: character,
                squadEnabled: settings.squadModeEnabled
            )
            let customCtx = DialogueContext(
                character: effectiveChar,
                date: date,
                calendar: POSIXDateFormatters.gregorianCalendar,
                streakDays: streakDays,
                breaksToday: stats.todayStats.breaksCompleted,
                dailyGoal: settings.dailyBreakGoal,
                totalRests: stats.lifetimeRestActionsCount,
                continuousWorkMinutes: continuousWorkMinutes,
                skippedYesterday: stats.didSkipBreakYesterday,
                daysSinceLastOpen: stats.daysSinceLastActiveDay,
                eyeScore: stats.todayStats.eyeScore,
                isStrictMode: settings.discipline == .strict,
                isSmartPauseActive: false,
                tone: settings.companionTone,
                chattiness: settings.companionChattiness,
                contextualCopyEnabled: settings.contextualCopyEnabled,
                squadModeEnabled: settings.squadModeEnabled,
                masteryCounts: SpecialtyMasteryStore.shared.snapshotRawCounts()
            )
            if let domain = PlannedBreakSpecialtyMatcher.domain(forPlannedBreakTitle: title),
               effectiveChar.specialty == domain,
               let domainLine = DialogueEngine.shared.deliverLine(situation: .breakStart, context: customCtx, forceSpeak: true) {
                return "\(title): \(domainLine)"
            }
            return "\(title): step back gently and give your eyes open-space rest."
        }

        // Elevate contextual situations when warranted while always falling back cleanly to break_start
        if ctx.continuousWorkMinutes >= 40,
           let longLine = DialogueEngine.shared.deliverLine(situation: .longContinuousWork, context: ctx, forceSpeak: false) {
            return longLine
        }
        if ctx.timeBucket == .lateNightOwl,
           let nightLine = DialogueEngine.shared.deliverLine(situation: .lateNight, context: ctx, forceSpeak: false) {
            return nightLine
        }

        if let text = DialogueEngine.shared.deliverLine(situation: .breakStart, context: ctx, forceSpeak: true) {
            return text
        }
        return breakType.randomGuidanceMessage()
    }

    // MARK: - 4. Peak-End Restorative Finale Messages
    public func breakFinaleHeadline(
        breaksToday: Int,
        streakDays: Int,
        shieldsCount: Int,
        character: MascotCharacter = AppSettings.shared.activeMascot
    ) -> String {
        let settings = AppSettings.shared
        guard settings.companionEnabled else {
            if streakDays >= 7 { return "Clarified & Unstoppable!" }
            if breaksToday >= settings.dailyBreakGoal { return "Daily Goal Sealed!" }
            if shieldsCount > 0 && streakDays >= 3 { return "Smooth Focus Protected!" }
            return "Eyes Rested & Refreshed"
        }
        let stats = StatsManager.shared
        let ctx = DialogueContext(
            character: character,
            date: Date(),
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: streakDays,
            breaksToday: breaksToday,
            dailyGoal: settings.dailyBreakGoal,
            totalRests: stats.lifetimeRestActionsCount,
            continuousWorkMinutes: 0,
            skippedYesterday: stats.didSkipBreakYesterday,
            daysSinceLastOpen: stats.daysSinceLastActiveDay,
            eyeScore: stats.todayStats.eyeScore,
            isStrictMode: settings.discipline == .strict,
            isSmartPauseActive: false,
            tone: settings.companionTone,
            chattiness: settings.companionChattiness,
            contextualCopyEnabled: settings.contextualCopyEnabled
        )

        let situation = finaleSituation(breaksToday: breaksToday, dailyGoal: settings.dailyBreakGoal, streakDays: streakDays)
        if let line = DialogueEngine.shared.deliverLine(situation: situation, context: ctx, forceSpeak: true) {
            return line
        }

        if streakDays >= 7 { return "Clarified & Unstoppable!" }
        if breaksToday >= settings.dailyBreakGoal { return "Daily Goal Sealed!" }
        if shieldsCount > 0 && streakDays >= 3 { return "Smooth Focus Protected!" }
        return "Eyes Rested & Refreshed"
    }

    public func finaleSituation(breaksToday: Int, dailyGoal: Int, streakDays: Int) -> DialogueSituation {
        if breaksToday == 1 {
            return .firstBreakOfDay
        }
        if breaksToday == dailyGoal {
            return .goalHit
        }
        if [3, 7, 14, 21, 30, 50, 100].contains(streakDays) && breaksToday == 1 {
            return .streakMilestone
        }
        if [3, 7, 14, 21, 30, 50, 100].contains(streakDays) && breaksToday <= 2 {
            return .streakMilestone
        }
        return .breakComplete
    }

    public func breakFinaleImpactLine(workSecondsToday: TimeInterval, breaksToday: Int) -> String {
        let protectedMins = max(20, breaksToday * 20)
        let hours = protectedMins / 60
        let mins = protectedMins % 60
        let focusSpan = hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
        return "20s rest complete · \(focusSpan) eye comfort banked today"
    }

    // MARK: - 5. Interactive Pet / Event Dialogue
    public func petReaction(character: MascotCharacter, eyeScore: Int, streakDays: Int) -> String {
        deliverPetReaction(character: character, eyeScore: eyeScore, streakDays: streakDays).primaryText
    }

    public func deliverPetReaction(
        character: MascotCharacter,
        eyeScore: Int,
        streakDays: Int
    ) -> DialogueDelivery {
        let stats = StatsManager.shared
        let settings = AppSettings.shared
        guard settings.companionEnabled else {
            return .line(
                id: "neutral.tap_pet",
                text: "\(stats.todayStats.breaksCompleted) of \(settings.dailyBreakGoal) breaks completed today.",
                rarity: .common
            )
        }
        let ctx = DialogueContext(
            character: character,
            date: Date(),
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: streakDays,
            breaksToday: stats.todayStats.breaksCompleted,
            dailyGoal: settings.dailyBreakGoal,
            totalRests: stats.lifetimeRestActionsCount,
            continuousWorkMinutes: stats.todayContinuousWorkMinutes,
            skippedYesterday: stats.didSkipBreakYesterday,
            daysSinceLastOpen: stats.daysSinceLastActiveDay,
            eyeScore: eyeScore,
            isStrictMode: settings.discipline == .strict,
            isSmartPauseActive: false,
            tone: settings.companionTone,
            chattiness: settings.companionChattiness,
            contextualCopyEnabled: settings.contextualCopyEnabled
        )
        return DialogueEngine.shared.deliver(situation: .tapPet, context: ctx, forceSpeak: true)
            ?? .line(id: "fallback.tap_pet", text: "\(stats.todayStats.breaksCompleted) of \(settings.dailyBreakGoal) breaks completed today.", rarity: .common)
    }

    public func deliverEvent(
        situation: DialogueSituation,
        character: MascotCharacter = AppSettings.shared.activeMascot,
        forceSpeak: Bool = false
    ) -> DialogueDelivery? {
        guard AppSettings.shared.companionEnabled else { return nil }
        let ctx = DialogueContext.live(character: character)
        return DialogueEngine.shared.deliver(situation: situation, context: ctx, forceSpeak: forceSpeak)
    }

    // MARK: - 6. Courtesy Meeting Resume Whisper & Shield Notice
    public func courtesyResumeSubtitle(character: MascotCharacter) -> String {
        guard AppSettings.shared.companionEnabled else {
            return "Paused quietly until your call ended"
        }
        let ctx = DialogueContext.live(character: character)
        if let text = DialogueEngine.shared.deliverLine(situation: .meetingEnded, context: ctx, forceSpeak: false) {
            return text
        }
        return "\(character.name) waited quietly until your call ended"
    }

    public func restShieldNotice(character: MascotCharacter, streakDays: Int) -> String {
        guard AppSettings.shared.companionEnabled else {
            return "Rest Shield saved your \(streakDays)-day streak!"
        }
        let ctx = DialogueContext(
            character: character,
            date: Date(),
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: streakDays,
            breaksToday: StatsManager.shared.todayStats.breaksCompleted,
            dailyGoal: AppSettings.shared.dailyBreakGoal,
            totalRests: StatsManager.shared.lifetimeRestActionsCount,
            continuousWorkMinutes: StatsManager.shared.todayContinuousWorkMinutes,
            skippedYesterday: StatsManager.shared.didSkipBreakYesterday,
            daysSinceLastOpen: StatsManager.shared.daysSinceLastActiveDay,
            eyeScore: StatsManager.shared.todayStats.eyeScore,
            isStrictMode: AppSettings.shared.discipline == .strict,
            isSmartPauseActive: MeetingDetector.shared.isMeetingOrRecordingActive,
            tone: AppSettings.shared.companionTone,
            chattiness: AppSettings.shared.companionChattiness,
            contextualCopyEnabled: AppSettings.shared.contextualCopyEnabled
        )
        if let text = DialogueEngine.shared.deliverLine(situation: .restShieldUsed, context: ctx, forceSpeak: true) {
            return text
        }
        return "Rest Shield saved your \(streakDays)-day streak!"
    }
}
