import Foundation

/// Provides calm, concise microcopy across Iris wellness reminders, break screens, and stats notices.
public final class ContextualCopyEngine {
    public static let shared = ContextualCopyEngine()

    private init() {}

    // MARK: - 1. Wellness Popup Headlines
    public func wellnessHeadline(kind: String) -> String {
        defaultWellnessHeadline(kind: kind)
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

    // MARK: - 2. Frictionless Micro-Action Labels
    public func tinyActionLabel(kind: String) -> String {
        WellnessPopupCategorySpec.forKind(kind).actionVerb
    }

    // MARK: - 3. Full Break Overlay Guidance (<= 2 Lines)
    public func breakGuidance(for breakType: BreakType) -> String {
        if case .custom(_, let title) = breakType {
            return "\(title): step back gently and give your eyes open-space rest."
        }
        return breakType.randomGuidanceMessage()
    }

    // MARK: - 4. Peak-End Restorative Finale Messages
    public func breakFinaleHeadline(
        breaksToday: Int,
        streakDays: Int,
        shieldsCount: Int
    ) -> String {
        let settings = AppSettings.shared
        if streakDays >= 7 { return "Clarified & Unstoppable!" }
        if breaksToday >= settings.dailyBreakGoal { return "Daily Goal Sealed!" }
        if shieldsCount > 0 && streakDays >= 3 { return "Smooth Focus Protected!" }
        return "Eyes Rested & Refreshed"
    }

    public func breakFinaleImpactLine(workSecondsToday: TimeInterval, breaksToday: Int) -> String {
        let protectedMins = max(20, breaksToday * 20)
        let hours = protectedMins / 60
        let mins = protectedMins % 60
        let focusSpan = hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
        return "20s rest complete · \(focusSpan) eye comfort banked today"
    }

    // MARK: - 5. Smart Pause & Shield Notices
    public func courtesyResumeSubtitle() -> String {
        "Paused quietly until your call ended"
    }

    public func restShieldNotice(streakDays: Int) -> String {
        "Rest Shield saved your \(streakDays)-day streak!"
    }
}
