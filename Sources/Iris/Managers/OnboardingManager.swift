import AppKit
import Combine
import Foundation
import SwiftUI

public final class OnboardingManager: ObservableObject {
    public static let shared = OnboardingManager()

    public static let currentOnboardingVersion = 1

    public enum Keys {
        public static let completedVersion = "iris_onboardingCompletedVersion"
        public static let lastStep = "iris_onboardingLastStep"
    }

    /// Legacy settings & stats keys present on `main` (v3.1.1 and earlier) used to distinguish fresh installs from upgraders.
    private static let legacySignalKeys: [String] = [
        "iris_recorded_dates_v1",
        "iris_shortBreakInterval",
        "iris_discipline",
        "iris_uiStyle",
        "iris_activeMascot",
        "iris_dailyBreakGoal",
        "iris_colorTheme",
        "iris_start_at_login"
    ]

    @Published public private(set) var isPresenting: Bool = false
    @Published public var currentStep: OnboardingStep = .welcome
    @Published public var draft: OnboardingDraftSettings = OnboardingDraftSettings()
    @Published public var isShowingSkipConfirmation: Bool = false
    @Published public var isRunningDemoBreak: Bool = false
    @Published public var didPlayFinaleCelebration: Bool = false
    @Published public var lastDemoMessage: String? = nil

    private let defaults: UserDefaults
    private let commitToSystemServices: Bool
    private var snapshotUIStyle: IrisUIStyle?
    private var snapshotColorTheme: IrisColorTheme?
    private var snapshotShowMenuBarTimer: Bool?
    private var demoSnapshotUIStyle: IrisUIStyle?
    private var demoSnapshotColorTheme: IrisColorTheme?
    private var demoSnapshotDiscipline: DisciplineLevel?
    private var demoSnapshotMascot: MascotCharacter?
    private var demoSnapshotBreakStyle: String?
    private var demoSnapshotAmbientVisual: String?
    private var demoSnapshotScreenTexture: String?
    private var demoSnapshotTextureColor: String?
    private var isReplaySession: Bool = false

    private convenience init() {
        self.init(defaults: .standard, commitToSystemServices: true)
    }

    internal init(defaults: UserDefaults, commitToSystemServices: Bool = true) {
        self.defaults = defaults
        self.commitToSystemServices = commitToSystemServices
    }

    // MARK: - Fresh Install & Upgrader Detection

    public static func hasLegacyUserData(in defaults: UserDefaults) -> Bool {
        for key in legacySignalKeys {
            if defaults.object(forKey: key) != nil {
                return true
            }
        }
        for key in defaults.dictionaryRepresentation().keys {
            if key.hasPrefix("iris_daily_stats_v2_") || key.hasPrefix("iris_daily_pillars_v1") {
                return true
            }
        }
        return false
    }

    public func shouldShowOnboardingOnLaunch(arguments: [String] = CommandLine.arguments) -> Bool {
        if arguments.contains("--reset-onboarding") {
            resetOnboardingState()
            return true
        }

        let completed = defaults.integer(forKey: Keys.completedVersion)
        if completed >= Self.currentOnboardingVersion {
            return false
        }

        // Existing users upgrading without onboarding version key should NOT be forced into setup.
        if Self.hasLegacyUserData(in: defaults) {
            defaults.set(Self.currentOnboardingVersion, forKey: Keys.completedVersion)
            defaults.removeObject(forKey: Keys.lastStep)
            return false
        }

        return true
    }

    public func resetOnboardingState() {
        defaults.removeObject(forKey: Keys.completedVersion)
        defaults.removeObject(forKey: Keys.lastStep)
    }

    @discardableResult
    public func handleAppLaunch(arguments: [String] = CommandLine.arguments) -> Bool {
        guard shouldShowOnboardingOnLaunch(arguments: arguments) else {
            return false
        }

        let savedStepRaw = defaults.integer(forKey: Keys.lastStep)
        let resumeStep = OnboardingStep(rawValue: savedStepRaw) ?? .welcome
        startFlow(at: resumeStep, replay: false)
        return true
    }

    // MARK: - Tour Lifecycle

    public func replayTour() {
        startFlow(at: .welcome, replay: true)
    }

    public func startFlow(at step: OnboardingStep = .welcome, replay: Bool = true) {
        let settings = AppSettings.shared
        snapshotUIStyle = settings.uiStyle
        snapshotColorTheme = settings.colorTheme
        snapshotShowMenuBarTimer = settings.showMenuBarTimer
        isReplaySession = replay

        draft = OnboardingDraftSettings(
            uiStyle: replay ? settings.uiStyle : .playful,
            colorTheme: replay ? settings.colorTheme : .biophilicSage,
            activeMascot: replay ? settings.activeMascot : .ollie,
            discipline: replay ? settings.discipline : .firm,
            dailyBreakGoal: replay ? settings.dailyBreakGoal : 8,
            smartPauseEnabled: replay ? (settings.pauseOnCameraMic || settings.pauseOnScreenShare) : true,
            startAtLogin: replay ? LaunchAtLoginManager.shared.isEnabled : false,
            strictModeAcknowledged: replay && settings.discipline == .strict
        )

        didPlayFinaleCelebration = false
        isShowingSkipConfirmation = false
        isRunningDemoBreak = false
        lastDemoMessage = nil
        currentStep = step
        isPresenting = true

        if !replay {
            defaults.set(step.rawValue, forKey: Keys.lastStep)
        }

        if commitToSystemServices {
            OnboardingWindowController.shared.showWindow()
        }
        if step == .findIris {
            if commitToSystemServices {
                MenuBarSpotlightController.shared.beginSpotlight()
            }
            triggerFinaleCelebrationIfNeeded()
        }
    }

    public func goToStep(_ step: OnboardingStep, animated: Bool = true) {
        if commitToSystemServices {
            HapticFeedbackService.shared.buttonTap()
        }
        currentStep = step
        if !isReplaySession {
            defaults.set(step.rawValue, forKey: Keys.lastStep)
        }

        if step == .findIris {
            if commitToSystemServices {
                MenuBarSpotlightController.shared.beginSpotlight()
            }
            triggerFinaleCelebrationIfNeeded()
        } else if commitToSystemServices {
            MenuBarSpotlightController.shared.endSpotlight()
        }
    }

    public func goNext() {
        guard canAdvanceFromCurrentStep else { return }
        if let next = currentStep.next {
            goToStep(next)
        } else {
            finishOnboarding()
        }
    }

    public func goBack() {
        guard let prev = currentStep.previous else { return }
        goToStep(prev)
    }

    public var canAdvanceFromCurrentStep: Bool {
        if currentStep == .rhythm && draft.discipline == .strict && !draft.strictModeAcknowledged {
            return false
        }
        return true
    }

    // MARK: - Live Look Preview (Step 3 Only)

    public func previewLook(style: IrisUIStyle? = nil, theme: IrisColorTheme? = nil) {
        if let style {
            draft.uiStyle = style
            AppSettings.shared.uiStyle = style
        }
        if let theme {
            draft.colorTheme = theme
            AppSettings.shared.colorTheme = theme
        }
    }

    public func requestSkipWithConfirmation() {
        HapticFeedbackService.shared.buttonTap()
        isShowingSkipConfirmation = true
    }

    public func confirmSkip() {
        isShowingSkipConfirmation = false
        restoreDemoBreakSnapshotIfNeeded()
        if commitToSystemServices {
            if !isReplaySession {
                let settings = AppSettings.shared
                settings.uiStyle = draft.uiStyle
                settings.colorTheme = draft.colorTheme
                settings.discipline = .firm
                settings.dailyBreakGoal = 8
                settings.pauseOnScreenShare = true
                settings.pauseOnCameraMic = true
                applyRecommendedBreakVisuals(OnboardingBreakThemeRecommendation.resolve(for: draft), to: settings)
            } else {
                restoreAppearanceSnapshotIfNeeded()
            }
        }

        completeAndDismiss(shouldStartWorkTimer: true)
    }

    public func finishOnboarding() {
        restoreDemoBreakSnapshotIfNeeded()
        if commitToSystemServices {
            HapticFeedbackService.shared.breakCompleted()
            AudioPlayerService.shared.playTinyWinChime(step: 4)

            let settings = AppSettings.shared
            settings.uiStyle = draft.uiStyle
            settings.colorTheme = draft.colorTheme
            settings.activeMascot = draft.activeMascot
            settings.discipline = draft.discipline
            settings.dailyBreakGoal = draft.dailyBreakGoal
            settings.pauseOnScreenShare = draft.smartPauseEnabled
            settings.pauseOnCameraMic = draft.smartPauseEnabled
            if !isReplaySession {
                applyRecommendedBreakVisuals(OnboardingBreakThemeRecommendation.resolve(for: draft), to: settings)
            }

            if draft.startAtLogin != LaunchAtLoginManager.shared.isEnabled {
                LaunchAtLoginManager.shared.setStartAtLogin(draft.startAtLogin)
            }
        }

        completeAndDismiss(shouldStartWorkTimer: true)
    }

    /// Called if user forcefully closes window mid-tour (e.g. Cmd+W) without skipping/finishing.
    public func handleWindowDismissedAbruptly() {
        restoreDemoBreakSnapshotIfNeeded()
        if commitToSystemServices {
            MenuBarSpotlightController.shared.endSpotlight()
        }
        guard isPresenting else { return }
        if commitToSystemServices {
            restoreAppearanceSnapshotIfNeeded()
        }
        isPresenting = false
        isRunningDemoBreak = false
        snapshotUIStyle = nil
        snapshotColorTheme = nil
        snapshotShowMenuBarTimer = nil

        if commitToSystemServices && isReplaySession && AppSettings.shared.autoStartOnLaunch && !TimerManager.shared.isWorkModeActive {
            TimerManager.shared.startWorkMode()
        }
    }

    private func completeAndDismiss(shouldStartWorkTimer: Bool) {
        restoreDemoBreakSnapshotIfNeeded()
        if commitToSystemServices {
            MenuBarSpotlightController.shared.endSpotlight()
        }
        defaults.set(Self.currentOnboardingVersion, forKey: Keys.completedVersion)
        defaults.removeObject(forKey: Keys.lastStep)
        isPresenting = false
        isRunningDemoBreak = false
        snapshotUIStyle = nil
        snapshotColorTheme = nil
        snapshotShowMenuBarTimer = nil

        if commitToSystemServices {
            OnboardingWindowController.shared.closeWindow()
            if shouldStartWorkTimer && (AppSettings.shared.autoStartOnLaunch || LaunchAtLoginManager.shared.isEnabled) {
                if !TimerManager.shared.isWorkModeActive {
                    TimerManager.shared.startWorkMode()
                }
            }
        }
    }

    // MARK: - Isolated 5-Second Demo Break (No Score/Break Stats Mutation)

    public func runDemoBreak() {
        guard !isRunningDemoBreak else { return }
        let settings = AppSettings.shared
        demoSnapshotUIStyle = settings.uiStyle
        demoSnapshotColorTheme = settings.colorTheme
        demoSnapshotDiscipline = settings.discipline
        demoSnapshotMascot = settings.activeMascot
        demoSnapshotBreakStyle = settings.breakStyle
        demoSnapshotAmbientVisual = settings.ambientVisual
        demoSnapshotScreenTexture = settings.screenTexture
        demoSnapshotTextureColor = settings.textureColor

        // Apply chosen look/discipline/companion + best-matched fullscreen ambient look for preview
        let recommendation = OnboardingBreakThemeRecommendation.resolve(for: draft)
        settings.uiStyle = draft.uiStyle
        settings.colorTheme = draft.colorTheme
        settings.activeMascot = draft.activeMascot
        settings.discipline = draft.discipline
        applyRecommendedBreakVisuals(recommendation, to: settings)

        isRunningDemoBreak = true
        lastDemoMessage = nil
        if commitToSystemServices {
            OnboardingWindowController.shared.hideTemporarilyForDemo()
            TimerManager.shared.startDemoBreak(duration: 5.0)
        }
    }

    public func finishDemoBreak(skipped: Bool) {
        restoreDemoBreakSnapshotIfNeeded()
        isRunningDemoBreak = false
        lastDemoMessage = skipped
            ? "Demo exited with Esc. Ready to start when you are."
            : "5-second rest demo complete! Zero penalties logged."
        if commitToSystemServices {
            OnboardingWindowController.shared.revealAfterDemo()
        }
    }

    private func applyRecommendedBreakVisuals(_ rec: OnboardingBreakThemeRecommendation, to settings: AppSettings) {
        settings.breakStyle = rec.breakStyle
        settings.ambientVisual = rec.ambientVisual
        settings.screenTexture = rec.screenTexture
        settings.textureColor = rec.textureColor
    }

    private func restoreDemoBreakSnapshotIfNeeded() {
        let settings = AppSettings.shared
        if let style = demoSnapshotUIStyle {
            settings.uiStyle = style
            demoSnapshotUIStyle = nil
        }
        if let theme = demoSnapshotColorTheme {
            settings.colorTheme = theme
            demoSnapshotColorTheme = nil
        }
        if let disc = demoSnapshotDiscipline {
            settings.discipline = disc
            demoSnapshotDiscipline = nil
        }
        if let mascot = demoSnapshotMascot {
            settings.activeMascot = mascot
            demoSnapshotMascot = nil
        }
        if let breakStyle = demoSnapshotBreakStyle {
            settings.breakStyle = breakStyle
            demoSnapshotBreakStyle = nil
        }
        if let ambient = demoSnapshotAmbientVisual {
            settings.ambientVisual = ambient
            demoSnapshotAmbientVisual = nil
        }
        if let texture = demoSnapshotScreenTexture {
            settings.screenTexture = texture
            demoSnapshotScreenTexture = nil
        }
        if let color = demoSnapshotTextureColor {
            settings.textureColor = color
            demoSnapshotTextureColor = nil
        }
    }

    private func restoreAppearanceSnapshotIfNeeded() {
        if let style = snapshotUIStyle {
            AppSettings.shared.uiStyle = style
        }
        if let theme = snapshotColorTheme {
            AppSettings.shared.colorTheme = theme
        }
        if let showTimer = snapshotShowMenuBarTimer {
            AppSettings.shared.showMenuBarTimer = showTimer
        }
    }

    private func triggerFinaleCelebrationIfNeeded() {
        guard !didPlayFinaleCelebration else { return }
        didPlayFinaleCelebration = true
        guard commitToSystemServices else { return }
        HapticFeedbackService.shared.celebrationBurst()
        if AppSettings.shared.soundEnabled && AppSettings.shared.playfulSoundsEnabled {
            AudioPlayerService.shared.playPlayfulCelebration()
        }
    }
}
