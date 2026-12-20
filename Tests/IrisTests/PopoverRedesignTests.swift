import Foundation
import SwiftUI
import Testing
@testable import Iris

@Suite("Menu panel, timing and accessibility")
struct PopoverRedesignTests {

    @Test("NextBreakRingPresentation computes fill progress clockwise from 0 to 1 safely")
    func ringProgressMath() {
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 1200, totalInterval: 1200) - 0.0) < 0.0001)
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 432, totalInterval: 1200) - 0.64) < 0.0001)
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 0, totalInterval: 1200) - 1.0) < 0.0001)

        // Clamping guards for extended/snoozed or negative edge values
        #expect(NextBreakRingPresentation.progress(timeRemaining: 1500, totalInterval: 1200) == 0.0)
        #expect(NextBreakRingPresentation.progress(timeRemaining: -5, totalInterval: 1200) == 1.0)
        #expect(NextBreakRingPresentation.progress(timeRemaining: 0, totalInterval: 0) == 1.0)
    }

    @Test("Break type caption formats Short break, Long break, and Custom break durations cleanly")
    func breakTypeCaptionFormatting() {
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .shortBreak, shortBreakDuration: 20, longBreakDuration: 300) == "Short break · 20 s")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .longBreak, shortBreakDuration: 20, longBreakDuration: 300) == "Long break · 5 m")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .custom(duration: 90, title: "Stretch"), shortBreakDuration: 20, longBreakDuration: 300) == "Stretch · 1 m 30 s")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .shortBreak, shortBreakDuration: 60, longBreakDuration: 300) == "Short break · 1 m")
    }

    @Test("VoiceOver countdown label formats exact singular/plural minutes and seconds")
    func voiceOverCountdownFormatting() {
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 432, state: .working)
                == "Next break in 7 minutes 12 seconds"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 61, state: .working)
                == "Next break in 1 minute 1 second"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 1200, state: .working)
                == "Next break in 20 minutes"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 45, state: .working)
                == "Next break in 45 seconds"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 300, state: .paused(reason: "Meeting"))
                == "Paused: Meeting, 5 minutes remaining"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 180, state: .idle)
                == "Idle, 3 minutes remaining"
        )
    }

    @Test("IrisProgressRingView builds on macOS 13 baseline and initializes with theme tokens")
    func sharedProgressRingInitializesCleanly() {
        let ring = IrisProgressRingView(
            diameter: 126,
            lineWidth: 6.5,
            progress: 0.64,
            colors: [PlayfulColor.primary, PlayfulColor.skyBlue],
            trackColor: Color.white.opacity(0.14),
            glowColor: PlayfulColor.primary.opacity(0.2)
        )
        #expect(ring.diameter == 126)
        #expect(ring.lineWidth == 6.5)
        #expect(abs(ring.progress - 0.64) < 0.0001)
    }

    private final class Fixture {
        let id = "iris.panel.tests.\(UUID())"
        var now = Date()
        lazy var defaults = UserDefaults(suiteName: id)!
        lazy var settings = AppSettings(defaults: defaults)
        lazy var stats = StatsManager(defaults: defaults)
        lazy var idle = IdleDetector(
            thresholdProvider: { 180 },
            environmentProbe: IdleEnvironmentProbe(
                hidIdleTime: { 2 }, isScreenLocked: { false }, isDisplayAsleep: { false },
                now: { [unowned self] in self.now }),
            observeSystemNotifications: false, startMonitoringImmediately: false
        )
        lazy var timer = TimerManager(
            settings: settings, idleDetector: idle, statsManager: stats,
            notificationCenter: NotificationCenter(), nowProvider: { [unowned self] in self.now },
            enableSystemEffects: false
        )

        init() {
            settings.discipline = .gentle
            settings.dailySnoozeLimit = 2
        }

        func advance(_ seconds: Int) {
            for _ in 0..<seconds {
                now.addTimeInterval(1)
                timer.tick()
            }
        }

        deinit { defaults.removePersistentDomain(forName: id) }
    }

    @Test("Stopping the timer flushes work time even before the next save")
    func stoppedActivityIsPersisted() {
        let f = Fixture()
        f.timer.startWorkMode()
        f.advance(4)
        f.timer.stopWorkMode()
        #expect(StatsManager(defaults: f.defaults).todayStats.workTimeSeconds == 4)
        f.timer.startWorkMode()
        f.advance(6)
        f.timer.stopWorkMode()
        #expect(StatsManager(defaults: f.defaults).todayStats.workTimeSeconds == 10)
    }

    @Test("Snooze extends a running interval once and respects the daily limit")
    func snoozeDuringWork() {
        let f = Fixture()
        #expect(!f.timer.snoozeBreak())
        f.settings.dailySnoozeLimit = 1
        f.timer.startWorkMode()
        let interval = f.timer.currentWorkInterval
        f.advance(10)
        #expect(f.timer.snoozeBreak())
        #expect(f.timer.currentWorkInterval == interval + 300)
        #expect(f.timer.timeRemaining == interval + 290)
        #expect(!f.timer.snoozeBreak())
        #expect(f.stats.snoozesUsedToday == 1)
    }

    @Test("Snoozing an active long break retries it in exactly five minutes")
    func snoozeActiveBreak() {
        let f = Fixture()
        f.timer.startWorkMode()
        f.timer.triggerBreak(type: .longBreak)
        #expect(f.timer.snoozeBreak())
        #expect(f.timer.timeRemaining == 300)
        #expect(f.timer.currentWorkInterval == 300)
        f.advance(299)
        #expect(f.timer.state == .working)
        f.advance(1)
        #expect(f.timer.state == .inBreak(.longBreak))
    }

    @Test("A manual pause blocks appointments, consumes no snoozes and resumes at its deadline")
    func timedPause() {
        let f = Fixture()
        f.timer.startWorkMode()
        let remaining = f.timer.timeRemaining
        f.settings.plannedBreaks = [.init(name: "Walk", timeString: POSIXDateFormatters.hhmm.string(from: f.now.addingTimeInterval(1)), durationMinutes: 15)]
        f.timer.pause(duration: 30)
        #expect(!f.timer.snoozeBreak())
        #expect(f.stats.snoozesUsedToday == 0)
        f.advance(29)
        #expect(f.timer.state == .paused(reason: nil))
        f.advance(1)
        #expect(f.timer.state == .working)
        #expect(f.timer.timeRemaining == remaining)
        #expect(f.timer.resumeDate == nil)
    }

    @Test("Strict mode blocks advance skip and snooze in the timer itself")
    func strictMode() {
        let f = Fixture()
        f.settings.discipline = .strict
        f.timer.startWorkMode()
        f.advance(14)
        let remaining = f.timer.timeRemaining
        f.timer.advanceSkipUpcomingBreak()
        #expect(f.timer.timeRemaining == remaining)
        #expect(!f.timer.snoozeBreak())
        f.timer.triggerBreak(type: .shortBreak)
        #expect(!f.timer.snoozeBreak())
        #expect(f.timer.isTakingBreak)
    }

    @Test("Standalone appointments display their own countdown and leave the timer off")
    func standaloneBreak() {
        let f = Fixture()
        let type = BreakType.custom(duration: 75, title: "Stretch")
        f.timer.triggerBreak(type: type)
        let display = TimerReadout(timer: f.timer, settings: f.settings)
        #expect(display.caption == "Stretch")
        #expect(display.time == "01:15")
        #expect(!f.timer.snoozeBreak())
        f.timer.completeBreak(type: type)
        #expect(!f.timer.isWorkModeActive)
        #expect(TimerReadout(timer: f.timer, settings: f.settings).heading == "Timer off")
    }

    @Test("Invalid times and empty schedules never silently become daily appointments")
    func appointmentValidation() {
        let f = Fixture()
        let vm = SettingsViewModel()
        #expect(f.settings.plannedBreaks.isEmpty)
        for time in ["24:00", "9:60", "noon", "9:5", ""] {
            vm.newPlannedBreakTime = time
            vm.saveNewPlannedBreak(settings: f.settings)
        }
        #expect(f.settings.plannedBreaks.isEmpty)
        vm.newPlannedBreakTime = " 9:05 "
        vm.newPlannedBreakDays = [3]
        vm.saveNewPlannedBreak(settings: f.settings)
        guard let saved = f.settings.plannedBreaks.first else {
            Issue.record("Valid appointment was rejected")
            return
        }
        #expect(saved.timeString == "09:05")
        vm.startEditing(plannedBreak: saved)
        vm.editPlannedBreakDays = []
        vm.saveEditing(settings: f.settings)
        #expect(f.settings.plannedBreaks == [saved])
        #expect(vm.editingPlannedBreakId == saved.id)
        #expect(AppSettings(defaults: f.defaults).plannedBreaks == [saved])
    }

    @Test("Stats created during unfinished setup do not suppress onboarding")
    func firstLaunchResume() {
        let f = Fixture()
        f.defaults.set(1, forKey: OnboardingManager.Keys.lastStep)
        _ = f.stats.todayStats
        let onboarding = OnboardingManager(defaults: f.defaults, commitToSystemServices: false)
        #expect(onboarding.shouldShowOnboardingOnLaunch(arguments: []))
    }
}
