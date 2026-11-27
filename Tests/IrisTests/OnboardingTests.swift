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
        #expect(firstLaunch.currentStep == .companion)
        #expect(defaults.integer(forKey: OnboardingManager.Keys.lastStep) == 4)

        // Simulate quitting and relaunching
        let secondLaunch = OnboardingManager(defaults: defaults, commitToSystemServices: false)
        #expect(secondLaunch.handleAppLaunch(arguments: []) == true)
        #expect(secondLaunch.currentStep == .companion)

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

    @Test("Companion catalog covers all 5 mascots with concise vibe copy")
    func companionCatalogMatchesAllCharacters() {
        let catalog = OnboardingCompanionDescriptor.catalog
        #expect(catalog.count == MascotCharacter.allCases.count)
        for item in catalog {
            #expect(!item.vibeLine.isEmpty)
            #expect(!item.hintTag.isEmpty)
        }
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
        // Playful + Sage + Ollie (default onboarding choices) -> Aurora Glow (never splitScreen/leather/tan)
        let playfulDefault = OnboardingBreakThemeRecommendation.resolve(
            uiStyle: .playful,
            colorTheme: .biophilicSage,
            mascot: .ollie
        )
        #expect(playfulDefault.breakStyle == "liquidGlass")
        #expect(playfulDefault.ambientVisual == "aurora")
        #expect(playfulDefault.screenTexture == "cuttingmat")
        #expect(playfulDefault.textureColor == "green")

        // Classic + Sage + Koa -> authentic Apple Liquid Glass
        let classicGlass = OnboardingBreakThemeRecommendation.resolve(
            uiStyle: .classic,
            colorTheme: .biophilicSage,
            mascot: .koa
        )
        #expect(classicGlass.breakStyle == "liquidGlass")
        #expect(classicGlass.ambientVisual == "liquid-glass")
        #expect(classicGlass.screenTexture == "brushedmetal")

        // Any Finley choice -> Ocean Waves
        let finleyWaves = OnboardingBreakThemeRecommendation.resolve(
            uiStyle: .classic,
            colorTheme: .indigoApricot,
            mascot: .finley
        )
        #expect(finleyWaves.breakStyle == "liquidGlass")
        #expect(finleyWaves.ambientVisual == "waves")

        // Playful + Matcha -> Aurora + purple cutting mat fallback
        let matchaPlayful = OnboardingBreakThemeRecommendation.resolve(
            uiStyle: .playful,
            colorTheme: .playfulMatcha,
            mascot: .barnaby
        )
        #expect(matchaPlayful.ambientVisual == "aurora")
        #expect(matchaPlayful.screenTexture == "cuttingmat")
        #expect(matchaPlayful.textureColor == "purple")

        // Indigo + Classic + Ollie -> Aurora Glow
        let classicIndigo = OnboardingBreakThemeRecommendation.resolve(
            uiStyle: .classic,
            colorTheme: .indigoApricot,
            mascot: .ollie
        )
        #expect(classicIndigo.ambientVisual == "aurora")
        #expect(classicIndigo.textureColor == "blue")
    }

    @Test("Demo break applies choice-matched ambient visuals and cleanly restores previous settings")
    func demoBreakAppliesAndRestoresBreakStyle() {
        let settings = AppSettings.shared
        let origUIStyle = settings.uiStyle
        let origTheme = settings.colorTheme
        let origMascot = settings.activeMascot
        let origDisc = settings.discipline
        let origBreakStyle = settings.breakStyle
        let origAmbient = settings.ambientVisual
        let origTexture = settings.screenTexture
        let origColor = settings.textureColor

        defer {
            settings.uiStyle = origUIStyle
            settings.colorTheme = origTheme
            settings.activeMascot = origMascot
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
        mgr.draft.uiStyle = .playful
        mgr.draft.colorTheme = .biophilicSage
        mgr.draft.activeMascot = .ollie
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
