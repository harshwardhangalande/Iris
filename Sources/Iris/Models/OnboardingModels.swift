import SwiftUI

// MARK: - Onboarding Steps (6 Screens + Integrated Finale Action on Step 6)
public enum OnboardingStep: Int, CaseIterable, Identifiable, Sendable {
    case welcome = 1
    case howItWorks = 2
    case chooseLook = 3
    case companion = 4
    case rhythm = 5
    case findIris = 6

    public var id: Int { rawValue }

    public var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }

    public var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }

    public var shortLabel: String {
        switch self {
        case .welcome: return OnboardingStrings.stepWelcome
        case .howItWorks: return OnboardingStrings.stepExplainer
        case .chooseLook: return OnboardingStrings.stepLook
        case .companion: return OnboardingStrings.stepCompanion
        case .rhythm: return OnboardingStrings.stepRhythm
        case .findIris: return OnboardingStrings.stepFindIris
        }
    }
}

// MARK: - Shared Motion Tokens (Spring-Only Primary Motion + Reduce Motion Safety)
public enum OnboardingMotionTokens {
    public static let windowEntrance: Animation = .spring(response: 0.48, dampingFraction: 0.82)
    public static let stepTransition: Animation = .spring(response: 0.50, dampingFraction: 0.86)
    public static let heroMorph: Animation = .spring(response: 0.54, dampingFraction: 0.84)
    public static let irisWake: Animation = .spring(response: 0.62, dampingFraction: 0.78)
    public static let staggerReveal: Animation = .spring(response: 0.46, dampingFraction: 0.84)
    public static let progressDot: Animation = .spring(response: 0.36, dampingFraction: 0.78)
    public static let cardHover: Animation = .spring(response: 0.28, dampingFraction: 0.68)
    public static let swatchRipple: Animation = .spring(response: 0.42, dampingFraction: 0.76)
    public static let spotlightPulse: Animation = .spring(response: 0.75, dampingFraction: 0.65)
    public static let staggerInterval: TimeInterval = 0.07
    public static let ambientCycleDuration: Double = 9.5
    public static let reduceMotionFade: Animation = .easeInOut(duration: 0.20)

    public static func transition(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reduceMotionFade : animation
    }
}

// MARK: - Data-Driven Companion Descriptor (Ready for Future Personality/Specialty Packs)
public struct OnboardingCompanionDescriptor: Identifiable {
    public let character: MascotCharacter
    public let vibeLine: String
    public let hintTag: String

    public var id: MascotCharacter { character }

    public static let catalog: [OnboardingCompanionDescriptor] = MascotCharacter.allCases.map { char in
        switch char {
        case .ollie:
            return OnboardingCompanionDescriptor(
                character: .ollie,
                vibeLine: OnboardingStrings.vibeOllie,
                hintTag: OnboardingStrings.tagOllie
            )
        case .pip:
            return OnboardingCompanionDescriptor(
                character: .pip,
                vibeLine: OnboardingStrings.vibePip,
                hintTag: OnboardingStrings.tagPip
            )
        case .koa:
            return OnboardingCompanionDescriptor(
                character: .koa,
                vibeLine: OnboardingStrings.vibeKoa,
                hintTag: OnboardingStrings.tagKoa
            )
        case .barnaby:
            return OnboardingCompanionDescriptor(
                character: .barnaby,
                vibeLine: OnboardingStrings.vibeBarnaby,
                hintTag: OnboardingStrings.tagBarnaby
            )
        case .finley:
            return OnboardingCompanionDescriptor(
                character: .finley,
                vibeLine: OnboardingStrings.vibeFinley,
                hintTag: OnboardingStrings.tagFinley
            )
        }
    }
}

// MARK: - Draft Configuration (Previewed Live for Aesthetics, Committed Atomically on Finish)
public final class OnboardingDraftSettings: ObservableObject {
    @Published public var uiStyle: IrisUIStyle
    @Published public var colorTheme: IrisColorTheme
    @Published public var activeMascot: MascotCharacter
    @Published public var discipline: DisciplineLevel
    @Published public var dailyBreakGoal: Int
    @Published public var smartPauseEnabled: Bool
    @Published public var startAtLogin: Bool
    @Published public var strictModeAcknowledged: Bool

    public init(
        uiStyle: IrisUIStyle = .playful,
        colorTheme: IrisColorTheme = .biophilicSage,
        activeMascot: MascotCharacter = .ollie,
        discipline: DisciplineLevel = .firm,
        dailyBreakGoal: Int = 8,
        smartPauseEnabled: Bool = true,
        startAtLogin: Bool = false,
        strictModeAcknowledged: Bool = false
    ) {
        self.uiStyle = uiStyle
        self.colorTheme = colorTheme
        self.activeMascot = activeMascot
        self.discipline = discipline
        self.dailyBreakGoal = dailyBreakGoal
        self.smartPauseEnabled = smartPauseEnabled
        self.startAtLogin = startAtLogin
        self.strictModeAcknowledged = strictModeAcknowledged
    }
}

// MARK: - Choice-Matched Break Overlay Theme Resolver
public struct OnboardingBreakThemeRecommendation: Equatable, Sendable {
    public let breakStyle: String
    public let ambientVisual: String
    public let screenTexture: String
    public let textureColor: String
    public let displayLabel: String

    public init(
        breakStyle: String,
        ambientVisual: String,
        screenTexture: String,
        textureColor: String,
        displayLabel: String
    ) {
        self.breakStyle = breakStyle
        self.ambientVisual = ambientVisual
        self.screenTexture = screenTexture
        self.textureColor = textureColor
        self.displayLabel = displayLabel
    }

    public static func resolve(for draft: OnboardingDraftSettings) -> OnboardingBreakThemeRecommendation {
        resolve(uiStyle: draft.uiStyle, colorTheme: draft.colorTheme, mascot: draft.activeMascot)
    }

    /// Picks the strongest full-screen ambient break backdrop and matching palette texture
    /// for the user's Look (Style + Palette) and Companion choices.
    public static func resolve(
        uiStyle: IrisUIStyle,
        colorTheme: IrisColorTheme,
        mascot: MascotCharacter
    ) -> OnboardingBreakThemeRecommendation {
        let fallbackTexture = matchedTactileFallback(for: uiStyle, colorTheme: colorTheme)
        let ambient = matchedAmbientVisual(uiStyle: uiStyle, colorTheme: colorTheme, mascot: mascot)

        return OnboardingBreakThemeRecommendation(
            breakStyle: "liquidGlass",
            ambientVisual: ambient.id,
            screenTexture: fallbackTexture.texture,
            textureColor: fallbackTexture.color,
            displayLabel: ambient.label
        )
    }

    private static func matchedAmbientVisual(
        uiStyle: IrisUIStyle,
        colorTheme: IrisColorTheme,
        mascot: MascotCharacter
    ) -> (id: String, label: String) {
        if mascot == .finley {
            return ("waves", "Ocean Waves")
        }

        switch uiStyle {
        case .classic:
            if colorTheme == .indigoApricot {
                return ("aurora", "Aurora Glow")
            }
            return ("liquid-glass", "Liquid Glass")

        case .playful:
            if mascot == .pip && colorTheme == .biophilicSage {
                return ("waves", "Pond Waves")
            }
            return ("aurora", "Aurora Glow")
        }
    }

    private static func matchedTactileFallback(
        for uiStyle: IrisUIStyle,
        colorTheme: IrisColorTheme
    ) -> (texture: String, color: String) {
        switch (uiStyle, colorTheme) {
        case (.classic, .indigoApricot), (.playful, .indigoApricot):
            return ("leather", "blue")
        case (.classic, _):
            return ("brushedmetal", "gray")
        case (.playful, .playfulMatcha):
            return ("cuttingmat", "purple")
        case (.playful, .biophilicSage):
            return ("cuttingmat", "green")
        }
    }
}

// MARK: - Localization-Ready Copy Table
public enum OnboardingStrings {
    private static func l(_ key: String, _ fallback: String) -> String {
        NSLocalizedString(key, value: fallback, comment: "")
    }

    public static var windowTitle: String { l("onboarding.window_title", "Welcome to Iris") }
    public static var skip: String { l("onboarding.action.skip", "Skip") }
    public static var back: String { l("onboarding.action.back", "Back") }
    public static var next: String { l("onboarding.action.next", "Continue") }
    public static var getStarted: String { l("onboarding.action.get_started", "Get Started") }
    public static var startTimer: String { l("onboarding.action.start_timer", "Start") }
    public static var tryDemoBreak: String { l("onboarding.action.demo_break", "Try a 5-second demo break") }

    public static var skipAlertTitle: String { l("onboarding.skip_alert.title", "Skip setup tour?") }
    public static var skipAlertBody: String { l("onboarding.skip_alert.body", "Iris will use sensible defaults and start gently in your menu bar. You can replay this tour anytime in Settings > About.") }
    public static var skipAlertConfirm: String { l("onboarding.skip_alert.confirm", "Skip Setup") }
    public static var skipAlertCancel: String { l("onboarding.skip_alert.cancel", "Keep Exploring") }

    public static var stepWelcome: String { l("onboarding.step.welcome", "Welcome") }
    public static var stepExplainer: String { l("onboarding.step.explainer", "20-20-20") }
    public static var stepLook: String { l("onboarding.step.look", "Look") }
    public static var stepCompanion: String { l("onboarding.step.companion", "Companion") }
    public static var stepRhythm: String { l("onboarding.step.rhythm", "Rhythm") }
    public static var stepFindIris: String { l("onboarding.step.find_iris", "Menu Bar") }

    // Screen 1
    public static var welcomeTitle: String { l("onboarding.welcome.title", "Meet Iris") }
    public static var welcomeTagline: String { l("onboarding.welcome.tagline", "Quiet, thoughtful eye rests built right into your menu bar.") }

    // Screen 2
    public static var explainerTitle: String { l("onboarding.explainer.title", "Every 20 minutes, look far") }
    public static var explainerSubtitle: String { l("onboarding.explainer.subtitle", "A brief 20-second pause at 20 feet lets your focusing muscles loosen naturally.") }
    public static var cardWorkLabel: String { l("onboarding.explainer.work_label", "Focus session") }
    public static var cardWorkValue: String { l("onboarding.explainer.work_value", "20 min") }
    public static var cardDistanceLabel: String { l("onboarding.explainer.distance_label", "Comfortable gaze") }
    public static var cardDistanceValue: String { l("onboarding.explainer.distance_value", "20 ft · 6 m") }
    public static var cardRestLabel: String { l("onboarding.explainer.rest_label", "Calm rest") }
    public static var cardRestValue: String { l("onboarding.explainer.rest_value", "20 sec") }

    // Screen 3
    public static var lookTitle: String { l("onboarding.look.title", "Choose your look") }
    public static var lookSubtitle: String { l("onboarding.look.subtitle", "Preview styles and palettes live—adjust them anytime in Settings.") }

    // Screen 4
    public static var companionTitle: String { l("onboarding.companion.title", "Meet your companion") }
    public static var companionSubtitle: String { l("onboarding.companion.subtitle", "Hover to say hello. Your companion cheers small rests without noisy alerts.") }
    public static var vibeOllie: String { l("onboarding.companion.vibe.ollie", "Calm nocturnal owl who nudges blinks and horizon gazes.") }
    public static var vibePip: String { l("onboarding.companion.vibe.pip", "Bouncy pond frog rooting for lively stretches and streaks.") }
    public static var vibeKoa: String { l("onboarding.companion.vibe.koa", "Easygoing eucalyptus koala tuned for posture and slow breaths.") }
    public static var vibeBarnaby: String { l("onboarding.companion.vibe.barnaby", "Spirited meadow bunny cheering crisp focus breaks and water sips.") }
    public static var vibeFinley: String { l("onboarding.companion.vibe.finley", "Warm sea otter bringing cozy face-rubs and steady pacing.") }
    public static var tagOllie: String { l("onboarding.companion.tag.ollie", "Calm Sight") }
    public static var tagPip: String { l("onboarding.companion.tag.pip", "Fresh Bounce") }
    public static var tagKoa: String { l("onboarding.companion.tag.koa", "Zen Pace") }
    public static var tagBarnaby: String { l("onboarding.companion.tag.barnaby", "Sharp Focus") }
    public static var tagFinley: String { l("onboarding.companion.tag.finley", "Steady Flow") }

    // Screen 5
    public static var rhythmTitle: String { l("onboarding.rhythm.title", "Set your rhythm") }
    public static var rhythmSubtitle: String { l("onboarding.rhythm.subtitle", "Pick how gently or firmly Iris guards your rests.") }
    public static var gentlePlain: String { l("onboarding.rhythm.gentle", "Skip anytime with a tap or Esc.") }
    public static var firmPlain: String { l("onboarding.rhythm.firm", "3-second pause or double-Esc before skipping.") }
    public static var strictPlain: String { l("onboarding.rhythm.strict", "Enforces full rests. Only ⌘⇧Esc emergency exits.") }
    public static var strictWarning: String { l("onboarding.rhythm.strict_warning", "In Strict mode you won't be able to skip breaks normally. Use ⌘⇧Esc only for emergencies.") }
    public static var strictConfirm: String { l("onboarding.rhythm.strict_confirm", "I understand breaks can't be skipped") }
    public static var loginExplain: String { l("onboarding.rhythm.login_notice", "Enabled when you click Start. macOS will show a brief login-item notice.") }

    // Screen 6 & Finale
    public static var findTitle: String { l("onboarding.find.title", "Find Iris in your menu bar") }
    public static var findSubtitleVisible: String { l("onboarding.find.visible", "No Dock clutter—click the Iris icon at the top of your screen anytime.") }
    public static var findSubtitleCrowded: String { l("onboarding.find.crowded", "Your menu bar is cozy near the notch—Iris may tuck behind it. Hiding the timer text frees space.") }
    public static var hideTimerButton: String { l("onboarding.find.hide_timer", "Use compact icon only") }
    public static var showTimerButton: String { l("onboarding.find.show_timer", "Show timer beside icon") }
    public static var spotlightCalloutTitle: String { l("onboarding.spotlight.title", "Iris lives here") }
    public static var spotlightCalloutSub: String { l("onboarding.spotlight.sub", "Click for stats, rests & settings") }
    public static var finaleReadyBanner: String { l("onboarding.finale.ready", "Everything is tuned and ready. Want to feel how a rest looks first?") }
}
