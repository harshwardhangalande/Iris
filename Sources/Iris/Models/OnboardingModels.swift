import SwiftUI

// MARK: - Onboarding Steps (5 Screens + Integrated Finale Action on Step 5)
public enum OnboardingStep: Int, CaseIterable, Identifiable, Sendable {
    case welcome = 1
    case howItWorks = 2
    case chooseLook = 3
    case rhythm = 4
    case findIris = 5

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

// MARK: - Draft Configuration (Previewed Live for Aesthetics, Committed Atomically on Finish)
public final class OnboardingDraftSettings: ObservableObject {
    @Published public var colorTheme: IrisColorTheme
    @Published public var discipline: DisciplineLevel
    @Published public var dailyBreakGoal: Int
    @Published public var smartPauseEnabled: Bool
    @Published public var startAtLogin: Bool
    @Published public var strictModeAcknowledged: Bool

    public init(
        colorTheme: IrisColorTheme = .biophilicSage,
        discipline: DisciplineLevel = .firm,
        dailyBreakGoal: Int = 8,
        smartPauseEnabled: Bool = true,
        startAtLogin: Bool = false,
        strictModeAcknowledged: Bool = false
    ) {
        self.colorTheme = colorTheme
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
        resolve(colorTheme: draft.colorTheme)
    }

    /// Picks the full-screen ambient break backdrop and matching palette texture
    /// for the user's chosen Color Theme.
    public static func resolve(
        colorTheme: IrisColorTheme
    ) -> OnboardingBreakThemeRecommendation {
        let fallbackTexture = matchedTactileFallback(for: colorTheme)
        let ambient = matchedAmbientVisual(colorTheme: colorTheme)

        return OnboardingBreakThemeRecommendation(
            breakStyle: "liquidGlass",
            ambientVisual: ambient.id,
            screenTexture: fallbackTexture.texture,
            textureColor: fallbackTexture.color,
            displayLabel: ambient.label
        )
    }

    private static func matchedAmbientVisual(
        colorTheme: IrisColorTheme
    ) -> (id: String, label: String) {
        switch colorTheme {
        case .indigoApricot:
            return ("aurora", "Aurora Glow")
        case .biophilicSage:
            return ("horizon", "Horizon")
        case .playfulMatcha:
            return ("liquid-glass", "Liquid Glass")
        }
    }

    private static func matchedTactileFallback(
        for colorTheme: IrisColorTheme
    ) -> (texture: String, color: String) {
        switch colorTheme {
        case .indigoApricot:
            return ("leather", "blue")
        case .playfulMatcha:
            return ("cuttingmat", "purple")
        case .biophilicSage:
            return ("brushedmetal", "gray")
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

    // Screen 4 & Finale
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
