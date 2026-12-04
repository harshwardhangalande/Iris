import Foundation
import Testing
@testable import Iris

@Suite("Timer, Sleep, Lock & Break Reconciliation Tests")
struct TimerAndIdleTests {

    private final class ClockBox {
        var now: Date
        var hidIdle: Double = 0
        var locked: Bool = false
        var displayAsleep: Bool = false

        init(start: Date = Date(timeIntervalSince1970: 1_760_000_000)) {
            self.now = start
        }

        func advance(by seconds: TimeInterval) {
            now = now.addingTimeInterval(seconds)
        }
    }

    private func makeHarness(
        shortInterval: TimeInterval = 1200,
        longDuration: TimeInterval = 300,
        idleThreshold: TimeInterval = 180
    ) -> (clock: ClockBox, suiteName: String, defaults: UserDefaults, settings: AppSettings, stats: StatsManager, center: NotificationCenter, idle: IdleDetector, timer: TimerManager) {
        let clock = ClockBox()
        let suiteName = "com.iris.timerTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let settings = AppSettings(defaults: defaults)
        settings.shortBreakInterval = shortInterval
        settings.longBreakDuration = longDuration
        settings.idleThreshold = idleThreshold
        settings.pauseOnCameraMic = false
        settings.pauseOnScreenShare = false

        let stats = StatsManager(defaults: defaults)
        let center = NotificationCenter()

        let probe = IdleEnvironmentProbe(
            hidIdleTime: { clock.hidIdle },
            isScreenLocked: { clock.locked },
            isDisplayAsleep: { clock.displayAsleep },
            now: { clock.now }
        )

        let idle = IdleDetector(
            thresholdProvider: { settings.idleThreshold },
            environmentProbe: probe,
            observeSystemNotifications: false,
            startMonitoringImmediately: false
        )

        let timer = TimerManager(
            settings: settings,
            idleDetector: idle,
            statsManager: stats,
            notificationCenter: center,
            nowProvider: { clock.now },
            enableSystemEffects: false
        )

        return (clock, suiteName, defaults, settings, stats, center, idle, timer)
    }

    @Test("Display sleep stops work countdown immediately and never un-idles when HID idle is below threshold")
    func displaySleepStopsWorkTimerImmediately() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        h.timer.startWorkMode()
        for _ in 0..<10 {
            h.clock.advance(by: 1)
            h.timer.tick()
        }
        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1190)
        #expect(h.stats.todayStats.workTimeSeconds == 10)

        // Display goes to sleep even though HID idle time is tiny (2s << 180s threshold)
        h.clock.hidIdle = 2.0
        h.clock.displayAsleep = true
        h.idle.handleScreenSleep()

        #expect(h.idle.isUserIdle == true)
        #expect(h.idle.isAwayFromScreen == true)
        #expect(h.timer.state == .idle)

        // Simulate 90s while display stays asleep with low HID idle checks firing every second
        for _ in 0..<90 {
            h.clock.advance(by: 1)
            h.clock.hidIdle = 5.0
            h.idle.checkIdleState()
            h.timer.tick()
        }

        #expect(h.idle.isUserIdle == true)
        #expect(h.timer.state == .idle)
        #expect(h.timer.timeRemaining == 1190)
        #expect(h.stats.todayStats.workTimeSeconds == 10)

        // Wake display after <10m away: resumes cleanly at exact saved remaining seconds
        h.clock.displayAsleep = false
        h.clock.hidIdle = 0
        h.idle.handleScreenWake()

        #expect(h.idle.isUserIdle == false)
        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1190)
    }

    @Test("Hardware display-asleep query pauses work timer on tick even if workspace notification was missed")
    func hardwareDisplayAsleepPausesOnTickWithoutNotification() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        h.timer.startWorkMode()
        h.clock.advance(by: 1)
        h.timer.tick()
        #expect(h.timer.timeRemaining == 1199)

        // Display sleeps in hardware probe without explicit notification
        h.clock.displayAsleep = true
        h.clock.hidIdle = 1.0
        h.clock.advance(by: 1)
        h.timer.tick()

        #expect(h.timer.state == .idle)
        #expect(h.timer.timeRemaining == 1199)
        #expect(h.stats.todayStats.workTimeSeconds == 1)
    }

    @Test("Notification lighting a locked display keeps work timer paused until actual unlock")
    func lockedDisplayWakeStaysIdleUntilUnlock() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        var resetNotifications = 0
        let obs = h.center.addObserver(forName: .irisIdleCycleReset, object: h.timer, queue: nil) { _ in
            resetNotifications += 1
        }
        defer { h.center.removeObserver(obs) }

        h.timer.startWorkMode()
        for _ in 0..<5 {
            h.clock.advance(by: 1)
            h.timer.tick()
        }
        #expect(h.timer.timeRemaining == 1195)

        h.clock.locked = true
        h.idle.handleScreenLocked()
        #expect(h.timer.state == .idle)

        h.clock.displayAsleep = true
        h.idle.handleScreenSleep()

        // Notification lights display briefly at +30s while still locked
        h.clock.advance(by: 30)
        h.clock.displayAsleep = false
        h.idle.handleScreenWake()
        h.timer.tick()

        #expect(h.idle.isAwayFromScreen == true)
        #expect(h.idle.isUserIdle == true)
        #expect(h.timer.state == .idle)
        #expect(h.timer.timeRemaining == 1195)

        // Display sleeps again and user returns 650s later -> unlock resets cycle (>=600s)
        h.clock.advance(by: 620)
        h.clock.locked = false
        h.idle.handleScreenUnlocked()

        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1200)
        #expect(resetNotifications == 1)
    }

    @Test("5-minute break completes on unlock when screen was locked & asleep past break end instead of resuming mid-break")
    func fiveMinuteBreakCompletesAcrossLockAndSleep() {
        let h = makeHarness(shortInterval: 60, longDuration: 300, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        var cycleResetPosted = false
        let obs = h.center.addObserver(forName: .irisIdleCycleReset, object: h.timer, queue: nil) { _ in
            cycleResetPosted = true
        }
        defer { h.center.removeObserver(obs) }

        h.timer.startWorkMode()
        h.timer.triggerBreak(type: .longBreak)
        #expect(h.timer.state == .inBreak(.longBreak))
        #expect(h.timer.timeRemaining == 300)

        // 20 seconds elapse before screen lock + sleep (4m40s remaining)
        for _ in 0..<20 {
            h.clock.advance(by: 1)
            h.timer.tick()
        }
        #expect(h.timer.timeRemaining == 280)

        h.clock.locked = true
        h.idle.handleScreenLocked()
        h.clock.displayAsleep = true
        h.idle.handleScreenSleep()

        // Mac sleeps with zero timer ticks for 320s (total elapsed = 340s > 300s break)
        h.clock.advance(by: 320)

        // Unlock triggers immediate wall-clock break completion without blocking on old remaining 280s
        h.clock.displayAsleep = false
        h.clock.locked = false
        h.idle.handleScreenWake()
        h.idle.handleScreenUnlocked()

        #expect(h.stats.todayStats.breaksCompleted == 1)
        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 60)
        #expect(h.timer.totalWorkSecondsAccumulated == 0)
        #expect(cycleResetPosted == false)
    }

    @Test("5-minute break unlocked early after sleep snaps immediately to accurate remaining wall-clock time")
    func fiveMinuteBreakUnlockedEarlyUsesWallClockRemainder() {
        let h = makeHarness(shortInterval: 1200, longDuration: 300, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        h.timer.startWorkMode()
        h.timer.triggerBreak(type: .longBreak)
        #expect(h.timer.timeRemaining == 300)

        h.clock.advance(by: 10)
        h.timer.tick()
        #expect(h.timer.timeRemaining == 290)

        h.clock.locked = true
        h.idle.handleScreenLocked()
        h.clock.displayAsleep = true
        h.idle.handleScreenSleep()

        // 110 seconds elapse while asleep (total elapsed = 120s -> 180s left)
        h.clock.advance(by: 110)

        h.clock.displayAsleep = false
        h.clock.locked = false
        h.idle.handleScreenWake()
        h.idle.handleScreenUnlocked()

        #expect(h.timer.state == .inBreak(.longBreak))
        #expect(h.timer.timeRemaining == 180)
        #expect(h.stats.todayStats.breaksCompleted == 0)

        // Finish remaining 180s cleanly
        for _ in 0..<180 {
            h.clock.advance(by: 1)
            h.timer.tick()
        }

        #expect(h.stats.todayStats.breaksCompleted == 1)
        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1200)
    }

    @Test("Break expiring while screen remains locked holds work timer idle until unlock so locked time never logs as work")
    func breakExpiredWhileStillLockedDefersWorkUntilUnlock() {
        let h = makeHarness(shortInterval: 1200, longDuration: 300, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        var cycleResetCount = 0
        let obs = h.center.addObserver(forName: .irisIdleCycleReset, object: h.timer, queue: nil) { _ in
            cycleResetCount += 1
        }
        defer { h.center.removeObserver(obs) }

        h.timer.startWorkMode()
        h.timer.triggerBreak(type: .longBreak)

        h.clock.advance(by: 5)
        h.timer.tick()
        h.clock.locked = true
        h.idle.handleScreenLocked()

        // Break ends while user is still locked away (at t = 350s)
        h.clock.advance(by: 345)
        h.timer.tick()

        #expect(h.stats.todayStats.breaksCompleted == 1)
        #expect(h.timer.state == .idle)
        #expect(h.stats.todayStats.workTimeSeconds == 0)

        // Locked an extra 10 minutes with ticks firing -> zero work logged, interval stays full
        for _ in 0..<100 {
            h.clock.advance(by: 6)
            h.timer.tick()
        }
        #expect(h.timer.state == .idle)
        #expect(h.timer.timeRemaining == 1200)
        #expect(h.stats.todayStats.workTimeSeconds == 0)

        // Unlock starts a fresh work cycle cleanly without spurious idle-reset alert
        h.clock.locked = false
        h.idle.handleScreenUnlocked()

        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1200)
        #expect(cycleResetCount == 0)
    }

    @Test("Timed pause expiring while locked waits until unlock to resume work")
    func timedPauseDefersResumeUntilUnlocked() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        h.timer.startWorkMode()
        h.timer.pause(duration: 60, reason: "Manual pause")
        h.clock.locked = true
        h.idle.handleScreenLocked()

        h.clock.advance(by: 120)
        h.timer.tick()
        #expect(h.timer.state == .paused(reason: "Manual pause"))

        h.clock.locked = false
        h.idle.handleScreenUnlocked()
        #expect(h.timer.state == .working)
    }

    @Test("Silent sleep suspension gap during work does not deduct fake work seconds or trigger false break")
    func silentSuspensionGapGuardPreservesWorkTime() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        h.timer.startWorkMode()
        for _ in 0..<10 {
            h.clock.advance(by: 1)
            h.timer.tick()
        }
        #expect(h.timer.timeRemaining == 1190)
        #expect(h.stats.todayStats.workTimeSeconds == 10)

        // Sudden 90s clock jump without prior notification
        h.clock.advance(by: 90)
        h.timer.tick()

        #expect(h.timer.state == .working)
        #expect(h.timer.timeRemaining == 1190)
        #expect(h.stats.todayStats.workTimeSeconds == 10)
    }

    @Test("Scheduled planned breaks do not trigger while display is asleep or screen is locked")
    func plannedBreakSuppressedWhileLockedOrDisplayAsleep() {
        let h = makeHarness(shortInterval: 1200, idleThreshold: 180)
        defer { h.defaults.removePersistentDomain(forName: h.suiteName) }

        let currentHM = POSIXDateFormatters.hhmm.string(from: h.clock.now)
        let weekday = POSIXDateFormatters.gregorianCalendar.component(.weekday, from: h.clock.now)
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        h.settings.plannedBreaks = [
            PlannedBreak(name: "Stand Up", timeString: currentHM, durationMinutes: 2, repeatDays: [isoWeekday], isEnabled: true)
        ]

        h.timer.startWorkMode()
        h.clock.locked = true
        h.idle.handleScreenLocked()
        h.clock.advance(by: 1)
        h.timer.tick()

        #expect(h.timer.state == .idle)
    }
}
