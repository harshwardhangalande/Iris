import AppKit
import Foundation
import Testing
@testable import Iris

@Suite("Onboarding First-Run, Spotlight & Draft Tests")
struct OnboardingTests {

    private func makeIsolatedDefaults() -> UserDefaults {
        let suite = "iris.onboarding.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test("A new install starts quietly and existing reminder and media choices survive updates")
    func quietFirstRun() {
        let fresh = makeIsolatedDefaults()
        AppSettings.prepareFirstRun(in: fresh)
        let settings = AppSettings(defaults: fresh)
        #expect(!settings.waterReminderEnabled && !settings.blinkReminderEnabled && !settings.postureReminderEnabled)
        #expect(!settings.stretchReminderEnabled && !settings.deepBreathReminderEnabled)
        #expect(!settings.pauseMediaOnBreak && !settings.autoMuteAudioOnBreak)
        settings.waterReminderEnabled = true
        AppSettings.prepareFirstRun(in: fresh)
        #expect(AppSettings(defaults: fresh).waterReminderEnabled)

        let existing = makeIsolatedDefaults()
        existing.set(900, forKey: "iris_shortBreakInterval")
        existing.set(false, forKey: "iris_blinkReminderEnabled")
        AppSettings.prepareFirstRun(in: existing)
        let updated = AppSettings(defaults: existing)
        #expect(updated.pauseMediaOnBreak && updated.stretchReminderEnabled && !updated.blinkReminderEnabled)
    }

    @Test("Fresh install triggers onboarding while existing users bypass it silently")
    func freshInstallVsUpgraderDetection() {
        let freshDefaults = makeIsolatedDefaults()
        let freshMgr = OnboardingManager(defaults: freshDefaults, commitToSystemServices: false)
        #expect(freshMgr.shouldShowOnboardingOnLaunch(arguments: []) == true)
        #expect(freshMgr.handleAppLaunch(arguments: []) == true)
        #expect(freshMgr.isPresenting == true)
        #expect(freshMgr.currentStep == .welcome)

        // Legacy upgrader with recorded stats key should NOT see onboarding
        let legacyDefaults = makeIsolatedDefaults()
        legacyDefaults.set(["2026-11-26"], forKey: "iris_recorded_dates_v1")
        let legacyMgr = OnboardingManager(defaults: legacyDefaults, commitToSystemServices: false)
        #expect(legacyMgr.shouldShowOnboardingOnLaunch(arguments: []) == false)
        #expect(legacyDefaults.integer(forKey: OnboardingManager.Keys.completedVersion) == OnboardingManager.currentOnboardingVersion)

        // Legacy upgrader with custom discipline setting also bypasses onboarding
        let prefsDefaults = makeIsolatedDefaults()
        prefsDefaults.set("gentle", forKey: "iris_discipline")
        let prefsMgr = OnboardingManager(defaults: prefsDefaults, commitToSystemServices: false)
        #expect(prefsMgr.shouldShowOnboardingOnLaunch(arguments: []) == false)
    }

    @Test("--reset-onboarding argument forces replay even if previously completed")
    func resetOnboardingFlagForcesLaunch() {
        let defaults = makeIsolatedDefaults()
        defaults.set(OnboardingManager.currentOnboardingVersion, forKey: OnboardingManager.Keys.completedVersion)

        let mgr = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        #expect(mgr.shouldShowOnboardingOnLaunch(arguments: ["Iris"]) == false)
        #expect(mgr.shouldShowOnboardingOnLaunch(arguments: ["Iris", "--reset-onboarding"]) == true)
        #expect(defaults.integer(forKey: OnboardingManager.Keys.completedVersion) == 0)
    }

    @Test("Resumes mid-flow step after quitting and clears resume state on finish or skip")
    func midFlowResumeAndCompletionCleanup() {
        let defaults = makeIsolatedDefaults()
        let firstLaunch = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        #expect(firstLaunch.handleAppLaunch(arguments: []) == true)
        firstLaunch.goNext() // step 2
        firstLaunch.goNext() // step 3
        firstLaunch.goNext() // step 4
        #expect(firstLaunch.currentStep == .rhythm)
        #expect(defaults.integer(forKey: OnboardingManager.Keys.lastStep) == 4)

        // Simulate quitting and relaunching
        let secondLaunch = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        #expect(secondLaunch.handleAppLaunch(arguments: []) == true)
        #expect(secondLaunch.currentStep == .rhythm)

        // Finishing clears lastStep and sets completedVersion
        secondLaunch.finishOnboarding()
        #expect(secondLaunch.isPresenting == false)
        #expect(defaults.object(forKey: OnboardingManager.Keys.lastStep) == nil)
        #expect(defaults.integer(forKey: OnboardingManager.Keys.completedVersion) == OnboardingManager.currentOnboardingVersion)
    }

    @Test("Strict discipline confirmation gates advancing past Step 5")
    func strictModeRequiresAcknowledgment() {
        let defaults = makeIsolatedDefaults()
        let mgr = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        mgr.startFlow(at: .rhythm, replay: false)

        // Firm is preselected and immediately advanceable
        #expect(mgr.draft.discipline == .firm)
        #expect(mgr.canAdvanceFromCurrentStep == true)

        // Strict blocks Continue until user acknowledges
        mgr.draft.discipline = .strict
        mgr.draft.strictModeAcknowledged = false
        #expect(mgr.canAdvanceFromCurrentStep == false)
        mgr.goNext()
        #expect(mgr.currentStep == .rhythm)

        mgr.draft.strictModeAcknowledged = true
        #expect(mgr.canAdvanceFromCurrentStep == true)
        mgr.goNext()
        #expect(mgr.currentStep == .findIris)
    }

    @Test("MenuBarManager statusItem visibility detects occluded and off-screen frames cleanly")
    func statusItemVisibilityEdgeCases() {
        #expect(
            MenuBarManager.evaluateStatusItemVisibility(
                buttonFrame: nil,
                buttonWindowVisible: true,
                buttonOccluded: false,
                screen: NSScreen.screens.first
            ) == .hidden
        )

        if let primary = NSScreen.screens.first {
            // Valid visible item inside right edge
            let validRect = NSRect(x: primary.frame.maxX - 90, y: primary.frame.maxY - 24, width: 32, height: 22)
            let result = MenuBarManager.evaluateStatusItemVisibility(
                buttonFrame: validRect,
                buttonWindowVisible: true,
                buttonOccluded: false,
                screen: primary
            )
            if case .visible = result {
                #expect(true)
            } else {
                Issue.record("Expected visible status item inside screen bounds")
            }

            // Off-screen clipped left of screen minX
            let clippedRect = NSRect(x: primary.frame.minX - 40, y: primary.frame.maxY - 24, width: 32, height: 22)
            #expect(
                MenuBarManager.evaluateStatusItemVisibility(
                    buttonFrame: clippedRect,
                    buttonWindowVisible: true,
                    buttonOccluded: false,
                    screen: primary
                ) == .behindNotchOrOverflow(screen: primary)
            )
        }
    }

    @Test("Demo break exits without recording skipped break penalty or auto-starting timer")
    func isolatedDemoBreakDoesNotMutateStats() {
        let timer = TimerManager.shared
        let stats = StatsManager.shared
        let prevSkipped = stats.todayStats.breaksSkipped
        let prevCompleted = stats.todayStats.breaksCompleted
        let wasActive = timer.isWorkModeActive

        defer {
            if !wasActive && timer.isWorkModeActive {
                timer.stopWorkMode()
            }
        }

        timer.startDemoBreak(duration: 5.0)
        #expect(timer.isDemoBreak == true)
        timer.skipBreak()
        #expect(timer.isDemoBreak == false)
        #expect(stats.todayStats.breaksSkipped == prevSkipped)
        #expect(stats.todayStats.breaksCompleted == prevCompleted)
    }

    @Test("Onboarding bundled app logo and real Finder menu bar screenshot load cleanly")
    func onboardingVisualAssetsLoad() {
        #expect(OnboardingResourceLoader.appIconImage() != nil)
        #expect(OnboardingResourceLoader.finderMenuBarImage() != nil)
    }

    @Test("Choice-matched demo break resolver picks optimal fullscreen ambient styles and avoids default tan leather")
    func choiceMatchedBreakRecommendations() {
        // Sage -> Horizon + brushedmetal fallback (never splitScreen/leather/tan)
        let sageDefault = OnboardingBreakThemeRecommendation.resolve(
            colorTheme: .biophilicSage
        )
        #expect(sageDefault.breakStyle == "liquidGlass")
        #expect(sageDefault.ambientVisual == "horizon")
        #expect(sageDefault.screenTexture == "brushedmetal")
        #expect(sageDefault.textureColor == "gray")

        // Indigo -> Aurora Glow
        let indigoTheme = OnboardingBreakThemeRecommendation.resolve(
            colorTheme: .indigoApricot
        )
        #expect(indigoTheme.breakStyle == "liquidGlass")
        #expect(indigoTheme.ambientVisual == "aurora")
        #expect(indigoTheme.textureColor == "blue")

        // Matcha -> Liquid Glass + purple cutting mat fallback
        let matchaTheme = OnboardingBreakThemeRecommendation.resolve(
            colorTheme: .playfulMatcha
        )
        #expect(matchaTheme.ambientVisual == "liquid-glass")
        #expect(matchaTheme.screenTexture == "cuttingmat")
        #expect(matchaTheme.textureColor == "purple")
    }

    @Test("Demo break applies choice-matched ambient visuals and cleanly restores previous settings")
    func demoBreakAppliesAndRestoresBreakStyle() {
        let settings = AppSettings.shared
        let origTheme = settings.colorTheme
        let origDisc = settings.discipline
        let origBreakStyle = settings.breakStyle
        let origAmbient = settings.ambientVisual
        let origTexture = settings.screenTexture
        let origColor = settings.textureColor

        defer {
            settings.colorTheme = origTheme
            settings.discipline = origDisc
            settings.breakStyle = origBreakStyle
            settings.ambientVisual = origAmbient
            settings.screenTexture = origTexture
            settings.textureColor = origColor
        }

        // Simulate custom saved settings before demo preview
        settings.breakStyle = "splitScreen"
        settings.screenTexture = "leather"
        settings.textureColor = "tan"
        settings.ambientVisual = "minimal"

        let defaults = makeIsolatedDefaults()
        let mgr = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        mgr.startFlow(at: .findIris, replay: true)
        mgr.draft.colorTheme = .indigoApricot
        mgr.draft.discipline = .firm

        mgr.runDemoBreak()
        #expect(mgr.isRunningDemoBreak == true)
        #expect(settings.breakStyle == "liquidGlass")
        #expect(settings.ambientVisual == "aurora")

        mgr.finishDemoBreak(skipped: false)
        #expect(mgr.isRunningDemoBreak == false)
        #expect(settings.breakStyle == "splitScreen")
        #expect(settings.screenTexture == "leather")
        #expect(settings.textureColor == "tan")
        #expect(settings.ambientVisual == "minimal")
    }
}
