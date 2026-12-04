import AVFoundation
import Foundation
import AppKit
import Testing
@testable import Iris

@Suite("Iris Security & Code Audit Tests")
struct IrisAuditTests {

    @Test("AppSettings clamps NaN, infinite, and out-of-range values")
    func appSettingsClamping() {
        let settings = AppSettings.shared
        let prevInterval = settings.shortBreakInterval
        let prevDuration = settings.shortBreakDuration
        let prevVolume = settings.soundVolume
        let prevSnoozes = settings.dailySnoozeLimit
        let prevVertical = settings.wellnessVerticalPosition
        let prevHorizontal = settings.wellnessHorizontalPosition
        let prevLockOffset = settings.lockScreenVerticalOffset

        defer {
            settings.shortBreakInterval = prevInterval
            settings.shortBreakDuration = prevDuration
            settings.soundVolume = prevVolume
            settings.dailySnoozeLimit = prevSnoozes
            settings.wellnessVerticalPosition = prevVertical
            settings.wellnessHorizontalPosition = prevHorizontal
            settings.lockScreenVerticalOffset = prevLockOffset
        }

        settings.shortBreakInterval = .nan
        #expect(settings.shortBreakInterval == 1200)

        settings.shortBreakInterval = 10
        #expect(settings.shortBreakInterval == 60)

        settings.shortBreakInterval = 999_999
        #expect(settings.shortBreakInterval == 43200)

        settings.shortBreakDuration = .infinity
        #expect(settings.shortBreakDuration == 20)

        settings.soundVolume = 3.5
        #expect(settings.soundVolume == 1.0)
        settings.soundVolume = -2.0
        #expect(settings.soundVolume == 0.0)
        settings.soundVolume = .nan
        #expect(settings.soundVolume == 0.8)

        settings.dailySnoozeLimit = -5
        #expect(settings.dailySnoozeLimit == 0)
        settings.dailySnoozeLimit = 99
        #expect(settings.dailySnoozeLimit == 20)

        settings.wellnessVerticalPosition = .nan
        #expect(abs(settings.wellnessVerticalPosition - 0.02) < 0.0001)
        settings.wellnessHorizontalPosition = 2.0
        #expect(abs(settings.wellnessHorizontalPosition - 0.95) < 0.0001)

        settings.lockScreenVerticalOffset = -500
        #expect(settings.lockScreenVerticalOffset == -250)
        settings.lockScreenVerticalOffset = 500
        #expect(settings.lockScreenVerticalOffset == 250)

        let prevBreathing = settings.showBreathingGuide
        defer { settings.showBreathingGuide = prevBreathing }
        settings.showBreathingGuide = false
        #expect(settings.showBreathingGuide == false)
        settings.showBreathingGuide = true
        #expect(settings.showBreathingGuide == true)
    }

    @Test("Saved wellness popup position defaults to top-right and persists custom values across app restart")
    func wellnessPositionPersistsAcrossRestart() {
        let suiteName = "com.iris.tests.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let fresh = AppSettings(defaults: isolatedDefaults)
        #expect(abs(fresh.wellnessHorizontalPosition - 0.95) < 0.0001)
        #expect(abs(fresh.wellnessVerticalPosition - 0.02) < 0.0001)

        // Update saved popup position (e.g. bottom-left / upper-right custom) and recreate AppSettings simulating quit + reopen
        fresh.wellnessHorizontalPosition = 0.82
        fresh.wellnessVerticalPosition = 0.14

        let reopened = AppSettings(defaults: isolatedDefaults)
        #expect(abs(reopened.wellnessHorizontalPosition - 0.82) < 0.0001)
        #expect(abs(reopened.wellnessVerticalPosition - 0.14) < 0.0001)

        let screen = NSRect(x: 0, y: 0, width: 1440, height: 869)
        let size = NSSize(width: 316, height: 104)
        let topRightFrame = WellnessManager.computeWindowFrame(
            visibleFrame: screen,
            windowSize: size,
            horizontalPosition: WellnessManager.normalizedHorizontalSlider(fresh.wellnessHorizontalPosition),
            verticalPosition: WellnessManager.normalizedVerticalSlider(fresh.wellnessVerticalPosition)
        )
        #expect(topRightFrame.midX > screen.midX)
        #expect(topRightFrame.maxY > screen.midY)
    }

    @Test("Empty overall and monthly reports return notEnoughData instead of 100%")
    func emptyReportsDoNotFabricate100() {
        let suiteName = "com.iris.tests.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let stats = StatsManager(defaults: isolatedDefaults)
        let overall = stats.overallReport()
        #expect(overall.overallScore == 0)
        #expect(overall.overallIndexLevel == .notEnoughData)
        #expect(overall.totalDaysTracked == 0)

        let monthly = stats.monthlyReport(for: Date())
        #expect(monthly.averageEyeScore == 0)
        #expect(monthly.overallIndexLevel == .notEnoughData)
    }

    @Test("Skipping a break always lowers eyeScore even after prior completions and before 15 minutes")
    func skippingBreakAlwaysReducesScore() {
        let suiteName = "com.iris.tests.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let stats = StatsManager(defaults: isolatedDefaults)

        // 1. Even before 15 minutes of screen time, skipping immediately benchmarks < 100
        stats.addWorkTime(seconds: 120)
        #expect(stats.todayStats.hasEnoughScreenTime == false)
        stats.recordBreakSkipped()
        #expect(stats.todayStats.hasEnoughScreenTime == true)
        #expect(stats.todayStats.eyeScore == 95)
        #expect(stats.todayStats.breakComplianceRatio == 0.0)
        #expect(stats.overallReport().overallScore == 95)

        // 2. Prior breaks + wellness habits must NOT bank a surplus that absorbs future skips
        stats.resetTodayStats()
        stats.addWorkTime(seconds: 1800)
        for _ in 0..<5 { stats.recordBreakCompleted() }
        for _ in 0..<4 { stats.recordWellnessCompleted(kind: "water") }
        #expect(stats.todayStats.eyeScore == 100)

        stats.recordBreakSkipped()
        #expect(stats.todayStats.eyeScore == 95)

        stats.recordAdvanceSkip()
        #expect(stats.todayStats.eyeScore == 91)

        // 3. Recovery credits still work after a deduction without banking surplus past 100
        stats.recordBreakCompleted()
        #expect(stats.todayStats.eyeScore == 94)
        stats.recordBreakCompleted()
        stats.recordBreakCompleted()
        #expect(stats.todayStats.eyeScore == 100)

        // Next advance skip after reaching 100 must deduct cleanly again
        stats.recordAdvanceSkip()
        #expect(stats.todayStats.eyeScore == 96)

        // 4. Legacy stats decoded without trackedPenaltyPoints still cannot stay 100 with skips
        var legacyDay = DailyStats(dateString: "2026-12-01")
        legacyDay.workTimeSeconds = 3600
        legacyDay.breaksCompleted = 15
        legacyDay.breaksSkipped = 1
        #expect(legacyDay.trackedPenaltyPoints == nil)
        #expect(legacyDay.eyeScore < 100)
    }

    @Test("Resetting today's specific day clears pillars, breaks, and snoozes")
    func resetSpecificDayClearsTodayPillars() {
        let suiteName = "com.iris.tests.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let stats = StatsManager(defaults: isolatedDefaults)
        stats.recordBreakCompleted()
        stats.recordBreakSnoozed()
        stats.recordWellnessCompleted(kind: "water")

        #expect(stats.todayStats.breaksCompleted == 1)
        #expect(stats.snoozesUsedToday == 1)
        #expect(stats.completedPillarsToday.contains(.water))

        let todayKey = StatsManager.dateKey(for: Date())
        stats.resetSpecificDayScore(dateString: todayKey)

        #expect(stats.todayStats.breaksCompleted == 0)
        #expect(stats.snoozesUsedToday == 0)
        #expect(stats.completedPillarsToday.isEmpty)
    }

    @Test("StatsManager historical cache invalidates when a past day is reset")
    func statsCachingInvalidatesAfterReset() {
        let suiteName = "com.iris.tests.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let stats = StatsManager(defaults: isolatedDefaults)
        stats.seedSampleMonthDataForTesting()

        let cal = POSIXDateFormatters.gregorianCalendar
        let day = cal.component(.day, from: Date())
        guard day > 1 else { return }

        let initialLifetime = stats.lifetimeRestActionsCount
        #expect(initialLifetime > 0)

        let yesterday = cal.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayKey = StatsManager.dateKey(for: yesterday)
        let yesterdayStats = stats.stats(for: -1)
        let yesterdayActions = yesterdayStats.breaksCompleted + yesterdayStats.wellnessCompleted

        stats.resetSpecificDayScore(dateString: yesterdayKey)
        #expect(stats.lifetimeRestActionsCount == initialLifetime - yesterdayActions)
    }

    @Test("POSIX date formatters and multi-display coordinate conversion produce expected offsets")
    func posixAndMultiDisplayCoordinates() {
        let d = Date(timeIntervalSince1970: 1_700_000_000)
        let dayKey = POSIXDateFormatters.yyyyMMdd.string(from: d)
        #expect(dayKey.count == 10)
        #expect(dayKey.contains("-"))

        let hhmm = POSIXDateFormatters.hhmm.string(from: d)
        #expect(hhmm.count == 5)
        #expect(hhmm.contains(":"))

        if let primary = NSScreen.screens.first {
            let localFull = primary.localFullScreenRect
            #expect(localFull.origin == .zero)
            #expect(localFull.size == primary.frame.size)

            let globalProbe = NSRect(
                x: primary.frame.origin.x + 120,
                y: primary.frame.origin.y + 80,
                width: 240,
                height: 48
            )
            let localProbe = primary.localContentRect(forGlobalRect: globalProbe)
            #expect(abs(localProbe.origin.x - 120) < 0.001)
            #expect(abs(localProbe.origin.y - 80) < 0.001)
        }
    }

    @Test("MediaPlaybackManager detects HLS streams even when PlaybackRate is omitted")
    func mediaPlaybackInfoParsesPlaybackStateWithoutRate() {
        let rateMissingPlaying = MediaPlaybackManager.parsePlaybackInfo(
            ["kMRMediaRemoteNowPlayingInfoTitle": "Episode 1"],
            fallbackPlaybackState: 1
        )
        #expect(rateMissingPlaying.isPlaying == true)
        #expect(rateMissingPlaying.title == "Episode 1")

        let rateZeroPaused = MediaPlaybackManager.parsePlaybackInfo(
            ["kMRMediaRemoteNowPlayingInfoPlaybackRate": NSNumber(value: 0.0), "kMRMediaRemoteNowPlayingInfoTitle": "IINA"],
            fallbackPlaybackState: 2
        )
        #expect(rateZeroPaused.isPlaying == false)

        let ratePositivePlaying = MediaPlaybackManager.parsePlaybackInfo(
            ["kMRMediaRemoteNowPlayingInfoPlaybackRate": NSNumber(value: 1.0)],
            fallbackPlaybackState: nil
        )
        #expect(ratePositivePlaying.isPlaying == true)

        // CoreAudio parent app helper queries should execute cleanly without crashing on invalid PIDs
        #expect(AudioHALHelper.resolveParentApplication(forPID: -1, rawBundleID: "") == nil)
        #expect(AudioHALHelper.isPIDOutputtingAudio(-1) == false)
    }

    @Test("IrisIdentityRank thresholds, labels, and progression order match tier chart")
    func identityRankTierChartOrder() {
        #expect(IrisIdentityRank.forLifetimeActions(0) == .mindfulStarter)
        #expect(IrisIdentityRank.forLifetimeActions(4) == .mindfulStarter)
        #expect(IrisIdentityRank.forLifetimeActions(5) == .focusApprentice)
        #expect(IrisIdentityRank.forLifetimeActions(20) == .rhythmKeeper)
        #expect(IrisIdentityRank.forLifetimeActions(50) == .visionGuardian)
        #expect(IrisIdentityRank.forLifetimeActions(100) == .masterOfFlow)

        #expect(IrisIdentityRank.mindfulStarter.nextRank == .focusApprentice)
        #expect(IrisIdentityRank.masterOfFlow.nextRank == nil)
        #expect(IrisIdentityRank.masterOfFlow.rangeLabel == "100+")
    }

    @Test("PopoverViewModel computes exact day offsets from calendar coordinates")
    func popoverCalendarDayOffsetCalculation() {
        let cal = POSIXDateFormatters.gregorianCalendar
        let now = Date()
        let todayComps = cal.dateComponents([.year, .month, .day], from: now)
        #expect(PopoverViewModel.dayOffsetFromToday(year: todayComps.year!, month: todayComps.month!, day: todayComps.day!, referenceDate: now) == 0)

        let yesterday = cal.date(byAdding: .day, value: -1, to: now)!
        let yComps = cal.dateComponents([.year, .month, .day], from: yesterday)
        #expect(PopoverViewModel.dayOffsetFromToday(year: yComps.year!, month: yComps.month!, day: yComps.day!, referenceDate: now) == -1)

        let vm = PopoverViewModel()
        vm.selectedDateOffset = -1
        #expect(vm.canStepDayForward == true)
        vm.stepDayForward()
        #expect(vm.selectedDateOffset == 0)
        #expect(vm.canStepDayForward == false)
        vm.stepDayForward()
        #expect(vm.selectedDateOffset == 0)
        vm.stepDayBackward()
        #expect(vm.selectedDateOffset == -1)
    }

    @Test("IrisSupportLinks exposes canonical HTTPS support and website URLs")
    func supportLinksAreCanonicalHTTPS() {
        #expect(IrisSupportLinks.buyMeACoffeeURL.scheme == "https")
        #expect(IrisSupportLinks.buyMeACoffeeURL.absoluteString == "https://buymeacoffee.com/harshwardhangalande")
        #expect(IrisSupportLinks.websiteURL.scheme == "https")
        #expect(IrisSupportLinks.websiteURL.absoluteString == "https://harshwardhangalande.github.io/Iris/")
        #expect(IrisSupportLinks.githubURL.absoluteString == "https://github.com/harshwardhangalande/Iris")
    }

    @Test("PopoverViewModel panel visibility gate defaults closed and toggles cleanly")
    func popoverPanelVisibilityGate() {
        let vm = PopoverViewModel()
        #expect(vm.isPanelOpen == false)
        vm.isPanelOpen = true
        vm.triggerOpenAnimation()
        #expect(vm.isPanelOpen == true)
        vm.isPanelOpen = false
        #expect(vm.isPanelOpen == false)
    }

    @Test("LivingIrisMood reflects score thresholds safely and clamps eyelid openness inside aperture")
    @MainActor
    func livingIrisMoodsAndApertureBounds() {
        var warmUp = DailyStats(dateString: "2026-11-26")
        warmUp.workTimeSeconds = 300 // < 15m
        let warmMood = LivingIrisMood.from(stats: warmUp)
        #expect(warmMood.title == "Warming Up")
        #expect(warmMood.eyelidOpenness > 0.4 && warmMood.eyelidOpenness < 1.0)

        var optimal = DailyStats(dateString: "2026-11-26")
        optimal.workTimeSeconds = 1800
        optimal.breaksCompleted = 4
        let optMood = LivingIrisMood.from(stats: optimal)
        #expect(optMood.title == "Bright-eyed · Optimal")
        #expect(optMood.eyelidOpenness == 1.0)
        #expect(optMood.pupilScale == 1.0)

        var sleepy = DailyStats(dateString: "2026-11-26")
        sleepy.workTimeSeconds = 1800
        sleepy.breaksSkipped = 10 // eyeScore < 60
        let sleepyMood = LivingIrisMood.from(stats: sleepy)
        #expect(sleepyMood.title == "Cozy & Sleepy · Heavy Eyes")
        #expect(sleepyMood.eyelidOpenness < optMood.eyelidOpenness)
        #expect(sleepyMood.eyelidOpenness >= 0.45)

        let gaugeVM = LivingIrisGaugeViewModel()
        gaugeVM.triggerBreakCompletionReactionIfNeeded(token: 1, lastCompletedAt: Date(), isPanelOpen: false, reduceMotion: false)
        #expect(gaugeVM.isSparkleBurstActive == false)
        gaugeVM.triggerBreakCompletionReactionIfNeeded(token: 1, lastCompletedAt: Date(), isPanelOpen: true, reduceMotion: true)
        #expect(gaugeVM.isSparkleBurstActive == true)
    }

    @Test("IrisGoalPresentation distinguishes over-goal extra breaks from recovery points")
    func goalPresentationFormatting() {
        let overGoal = IrisGoalPresentation.format(completed: 11, goal: 8)
        #expect(overGoal.isGoalHit == true)
        #expect(overGoal.primaryLabel == "Goal hit · 11/8")
        #expect(overGoal.badgeLabel == "+3 extra")
        #expect(!overGoal.badgeLabel.contains("pts"))

        let exactGoal = IrisGoalPresentation.format(completed: 8, goal: 8)
        #expect(exactGoal.isGoalHit == true)
        #expect(exactGoal.primaryLabel == "Goal hit · 8/8")
        #expect(exactGoal.badgeLabel == "Complete")

        let belowGoal = IrisGoalPresentation.format(completed: 5, goal: 8)
        #expect(belowGoal.isGoalHit == false)
        #expect(belowGoal.primaryLabel == "5/8 breaks")
        #expect(belowGoal.badgeLabel == "3 to go")
        #expect(abs(belowGoal.progressRatio - (5.0 / 8.0)) < 0.001)
    }

    @Test("All 4 StatsFlankStyle options remain preserved with distinct descriptions")
    func flankStyleOptionsPreserved() {
        #expect(StatsFlankStyle.allCases == [.breakdown, .sparkline, .legend, .minimal])
        for style in StatsFlankStyle.allCases {
            #expect(!style.title.isEmpty)
            #expect(!style.subtitle.isEmpty)
            #expect(!style.description.isEmpty)
        }
    }

    @Test("All 26 bundled MIT audio assets resolve cleanly and decode via AVAudioFile")
    func bundledMITAudioAssetsResolveAndDecode() throws {
        let expectedNames: [String] = [
            "bell-start", "bell-end",
            "bubbles-start", "bubbles-end",
            "coin-prefix", "coin-suffix",
            "flute-start", "flute-end",
            "harp-start", "harp-end",
            "original-start", "original-end",
            "piano-start", "piano-end",
            "twinkle-start", "twinkle-end",
            "v2-break-start", "v2-break-end",
            "whoosh-start", "whoosh-end",
            "reminder-blink",
            "reminder-posture",
            "reminder-ticked",
            "reminder-custom-touch",
            "reminder-custom-glow",
            "reminder-custom-chime"
        ]
        #expect(expectedNames.count == 26)
        for name in expectedNames {
            let url = try #require(AudioPlayerService.shared.resolveSoundURL(named: name), "Missing sound asset: \(name)")
            let audioFile = try AVAudioFile(forReading: url)
            let sampleRate = audioFile.processingFormat.sampleRate
            let duration = sampleRate > 0 ? Double(audioFile.length) / sampleRate : 0
            #expect(duration > 0.02, "Invalid duration for sound asset: \(name)")
        }
    }
}
