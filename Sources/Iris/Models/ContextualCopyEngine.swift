import Foundation

/// Contextual variable microcopy engine inspired by Zomato's Cocktail Party & Pratfall effects,
/// Nir Eyal's Hooked variable rewards, and Don Norman's Reflective identity design.
public final class ContextualCopyEngine {
    public static let shared = ContextualCopyEngine()

    public enum TimeBucket {
        case earlyMorning   // 05:00 - 10:59
        case middayFlow     // 11:00 - 16:59
        case eveningWindDown // 17:00 - 21:59
        case lateNightOwl   // 22:00 - 04:59

        public static func current(date: Date = Date()) -> TimeBucket {
            let hour = Calendar.current.component(.hour, from: date)
            switch hour {
            case 5...10: return .earlyMorning
            case 11...16: return .middayFlow
            case 17...21: return .eveningWindDown
            default: return .lateNightOwl
            }
        }
    }

    private var lastPickedIndex: [String: Int] = [:]

    private init() {}

    private func pickNonRepeating(key: String, from options: [String]) -> String {
        guard !options.isEmpty else { return "" }
        if options.count == 1 { return options[0] }
        let lastIdx = lastPickedIndex[key]
        let candidates = options.indices.filter { $0 != lastIdx }
        let chosen = candidates.randomElement() ?? 0
        lastPickedIndex[key] = chosen
        return options[chosen]
    }

    // MARK: - 1. Wellness Popup Contextual Microcopy (Compact, Punchy, Zero Truncation)
    public func wellnessHeadline(
        kind: String,
        character: MascotCharacter,
        date: Date = Date(),
        continuousWorkMinutes: Int = 0
    ) -> String {
        guard AppSettings.shared.contextualCopyEnabled else {
            return defaultWellnessHeadline(kind: kind)
        }

        let bucket = TimeBucket.current(date: date)
        let includeCompanion = AppSettings.shared.companionEnabled
        let cacheKeySuffix = includeCompanion ? character.rawValue : "neutral"

        switch kind {
        case "water":
            var pool: [String] = [
                "Hydration pit-stop",
                "Sip water > coffee",
                "Cool water refill"
            ]
            if includeCompanion {
                pool.insert("\(character.name): sip water", at: 0)
            }
            if bucket == .earlyMorning {
                pool.insert("Water beats 2nd coffee", at: 0)
            } else if bucket == .lateNightOwl {
                pool.insert("Late shift: sip water", at: 0)
            }
            return pickNonRepeating(key: "w_water_\(cacheKeySuffix)", from: pool)

        case "blink":
            var pool: [String] = [
                "Slow blink ×3 softly",
                "Staring contest over",
                "20ft check + soft blink"
            ]
            if includeCompanion {
                pool.append("\(character.name): fresh eyes")
            }
            if bucket == .lateNightOwl {
                pool.insert("Night glare? Blink ×3", at: 0)
            }
            return pickNonRepeating(key: "w_blink_\(cacheKeySuffix)", from: pool)

        case "posture":
            var pool: [String] = [
                "Un-turtle your shoulders",
                "Drop shoulders & jaw",
                "Tall spine reset"
            ]
            if includeCompanion {
                pool.append("\(character.name): sit tall")
            }
            if continuousWorkMinutes >= 35 {
                pool.insert("\(continuousWorkMinutes)m flow! Un-slouch", at: 0)
            }
            return pickNonRepeating(key: "w_posture_\(cacheKeySuffix)", from: pool)

        case "stretch":
            var pool: [String] = [
                "Stand & reach 10s",
                "15s chair breakup",
                "Roll wrists & chest"
            ]
            if includeCompanion {
                pool.append("\(character.name) stretches")
            }
            if bucket == .eveningWindDown {
                pool.insert("Shake off desk stiffness", at: 0)
            }
            return pickNonRepeating(key: "w_stretch_\(cacheKeySuffix)", from: pool)

        case "breath":
            var pool: [String] = [
                "Inhale 4s · exhale 6s",
                "1 calm deep breath",
                "Soft exhale · unclamp"
            ]
            if includeCompanion {
                pool.append("Breathe with \(character.name)")
            }
            return pickNonRepeating(key: "w_breath_\(cacheKeySuffix)", from: pool)

        default:
            return defaultWellnessHeadline(kind: kind)
        }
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

    // MARK: - 2. Frictionless "2-Second Tiny Win" Micro-Action Labels (BJ Fogg B = MAP)
    public func tinyActionLabel(kind: String) -> String {
        WellnessPopupCategorySpec.forKind(kind).actionVerb
    }

    // MARK: - 3. Full Break Overlay Guidance (Contextual + 20-20-20 Science)
    public func breakGuidance(
        for breakType: BreakType,
        character: MascotCharacter,
        continuousWorkMinutes: Int,
        streakDays: Int,
        date: Date = Date()
    ) -> String {
        guard AppSettings.shared.contextualCopyEnabled else {
            return breakType.randomGuidanceMessage()
        }

        let bucket = TimeBucket.current(date: date)
        let includeCompanion = AppSettings.shared.companionEnabled
        let cacheKeySuffix = includeCompanion ? character.rawValue : "neutral"

        switch breakType {
        case .shortBreak:
            var options = breakType.guidanceMessages
            if bucket == .lateNightOwl {
                options.append(
                    includeCompanion
                        ? "Late-night screen sprint: let \(character.name) guard your eyes while you look 20ft away."
                        : "Late-night screen sprint: soften your shoulders while you look 20ft away."
                )
            } else if bucket == .earlyMorning {
                options.append("Fresh morning pacing beats afternoon burnout—soften your gaze toward a far corner.")
            }
            if continuousWorkMinutes >= 40 {
                options.append("\(continuousWorkMinutes) minutes of uninterrupted flow! Let ciliary eye muscles completely release.")
            }
            if streakDays >= 3 {
                options.append("\(streakDays)-day streak alive! Twenty quiet seconds keeps your clarity sharp all evening.")
            }
            return pickNonRepeating(key: "brk_short_\(cacheKeySuffix)", from: options)

        case .longBreak:
            var options = breakType.guidanceMessages
            options.append(
                includeCompanion
                    ? "\(character.name) earned a tea break—walk away from every glowing rectangle for a few minutes."
                    : "You've earned a tea break—walk away from every glowing rectangle for a few minutes."
            )
            return pickNonRepeating(key: "brk_long_\(cacheKeySuffix)", from: options)

        case .custom(_, let title):
            return "\(title): step back gently and give your eyes real open-space rest."
        }
    }

    // MARK: - 4. Peak-End Rule Restorative Finale Messages
    public func breakFinaleHeadline(breaksToday: Int, streakDays: Int, shieldsCount: Int) -> String {
        if streakDays >= 7 {
            return "Clarified & Unstoppable!"
        } else if breaksToday >= AppSettings.shared.dailyBreakGoal {
            return "Daily Goal Sealed!"
        } else if shieldsCount > 0 && streakDays >= 3 {
            return "Smooth Focus Protected!"
        }
        return pickNonRepeating(
            key: "finale_head",
            from: [
                "Eyes Rested & Refreshed",
                "Ciliary Muscles Reset!",
                "Sharp Vision Preserved"
            ]
        )
    }

    public func breakFinaleImpactLine(workSecondsToday: TimeInterval, breaksToday: Int) -> String {
        let protectedMins = max(20, breaksToday * 20)
        let hours = protectedMins / 60
        let mins = protectedMins % 60
        let focusSpan = hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
        return "20s rest complete · \(focusSpan) eye comfort banked today"
    }

    // MARK: - 5. Interactive Pet / Tap Reaction Quips
    public func petReaction(character: MascotCharacter, eyeScore: Int, streakDays: Int) -> String {
        let bucket = TimeBucket.current()
        var lines: [String] = []

        switch character {
        case .ollie:
            lines = [
                "Hoo-hoo! Goggles calibrated at 20/20.",
                "Blink check? My owl eyes approve.",
                streakDays >= 2 ? "Wing-five on your \(streakDays)-day rhythm!" : "Ready when you are, night guardian."
            ]
            if bucket == .lateNightOwl {
                lines.append("Two night owls shipping clean code together.")
            }
        case .pip:
            lines = [
                "Ribbit! Don't forget H2O soon.",
                "Golden eyes spotted zero slouching!",
                "Boing! Tiny habits beat heroics."
            ]
        case .koa:
            lines = [
                "Soft shoulders, calm eucalyptus breeze.",
                "Notice one unclenched breath right now.",
                "Slow is smooth, smooth is sharp focus."
            ]
        case .barnaby:
            lines = [
                "*ear twitch* Look across the room once!",
                "Ears up—zero tension allowed here.",
                "Nose wiggle says you're doing great!"
            ]
        case .finley:
            lines = [
                "Floating calm! Need a quick splash?",
                "Cozy paws cheering your eye streak.",
                "Smooth waters ahead for your next sprint."
            ]
        }

        if eyeScore >= 92 {
            lines.append("Score \(eyeScore)%—elite digital ergonomics!")
        }
        return pickNonRepeating(key: "pet_\(character.rawValue)", from: lines)
    }

    // MARK: - 6. Courtesy Meeting Resume Whisper
    public func courtesyResumeSubtitle(character: MascotCharacter) -> String {
        guard AppSettings.shared.companionEnabled else {
            return "Paused quietly until your call ended"
        }
        return "\(character.name) waited quietly until your call ended"
    }
}
