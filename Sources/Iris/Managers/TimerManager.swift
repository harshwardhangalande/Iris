import Foundation
import Combine
import AppKit

public extension Notification.Name {
    static let irisBreakStarted = Notification.Name("irisBreakStarted")
    static let irisBreakEnded = Notification.Name("irisBreakEnded")
    static let irisBreakSkipped = Notification.Name("irisBreakSkipped")
    static let irisBreakSnoozed = Notification.Name("irisBreakSnoozed")
    static let irisBreakCompleted = Notification.Name("irisBreakCompleted")
    static let irisIdleCycleReset = Notification.Name("irisIdleCycleReset")
}

public enum AppState: Equatable {
    case working
    case inBreak(BreakType)
    case paused(reason: String?)
    case idle
}

public final class TimerManager: ObservableObject {
    public static let shared = TimerManager()

    @Published public private(set) var isWorkModeActive: Bool = false
    @Published public private(set) var state: AppState = .idle
    @Published public private(set) var timeRemaining: TimeInterval = 0
    @Published public private(set) var currentWorkInterval: TimeInterval = 1200
    @Published public private(set) var currentBreakDuration: TimeInterval = 0
    @Published public private(set) var totalWorkSecondsAccumulated: TimeInterval = 0
    @Published public private(set) var nextBreakType: BreakType = .shortBreak
    @Published public private(set) var isGraceWaitingForTyping: Bool = false
    @Published public private(set) var isDemoBreak: Bool = false

    public var isTakingBreak: Bool {
        if case .inBreak = state { return true }
        return false
    }
    public var isMeetingPause: Bool { isAutoPausedByMeeting }
    var resumeDate: Date? { pauseResumeTime }

    public var onBreakStarted: ((BreakType) -> Void)?
    public var onBreakEnded: (() -> Void)?

    public let idleDetector: IdleDetector

    private var ticker: AnyCancellable?
    private var plannedBreakTicker: AnyCancellable?
    private let settings: AppSettings
    private let statsManager: StatsManager
    private let notificationCenter: NotificationCenter
    private let nowProvider: () -> Date
    private let enableSystemEffects: Bool

    private var pauseResumeTime: Date?
    private var breakEndDate: Date?
    private var lastBreakHapticSecond: Int = -1
    private var pendingFreshCycleAfterBreakWhileAway: Bool = false
    private var lastWorkingTickDate: Date?
    private var isAutoPausedByMeeting = false
    private var wasWorkModeActiveBeforeBreak = true
    private var graceElapsedSeconds: Int = 0
    private var preIdleRemainingSeconds: TimeInterval?
    private var preIdleNextBreakType: BreakType?
    private var appNapActivity: NSObjectProtocol?

    public init(
        settings: AppSettings = .shared,
        idleDetector: IdleDetector? = nil,
        statsManager: StatsManager = .shared,
        notificationCenter: NotificationCenter = .default,
        nowProvider: @escaping () -> Date = Date.init,
        enableSystemEffects: Bool = true
    ) {
        self.settings = settings
        self.statsManager = statsManager
        self.notificationCenter = notificationCenter
        self.nowProvider = nowProvider
        self.enableSystemEffects = enableSystemEffects
        self.timeRemaining = settings.shortBreakInterval
        self.currentWorkInterval = settings.shortBreakInterval
        self.currentBreakDuration = settings.shortBreakInterval
        // tick() samples this same probe. Keep workspace notifications active
        // without a second one-second polling loop when the timer is stopped.
        self.idleDetector = idleDetector ?? IdleDetector(
            thresholdProvider: { settings.idleThreshold },
            startMonitoringImmediately: false
        )

        setupIdleCallbacks()
        if enableSystemEffects {
            setupPlannedBreakWatcher()
        }

        // Start initially stopped so user can launch it via "Start Iris"
        self.isWorkModeActive = false
        self.state = .idle
    }

    deinit {
        if let activity = appNapActivity {
            ProcessInfo.processInfo.endActivity(activity)
            appNapActivity = nil
        }
    }

    private func updatePowerActivityAssertion() {
        guard enableSystemEffects else { return }
        let shouldHoldActivity: Bool
        if case .working = state, isWorkModeActive, !idleDetector.isAwayFromScreen {
            shouldHoldActivity = true
        } else {
            shouldHoldActivity = false
        }

        if shouldHoldActivity && appNapActivity == nil {
            appNapActivity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "Iris active work countdown"
            )
        } else if !shouldHoldActivity, let existing = appNapActivity {
            ProcessInfo.processInfo.endActivity(existing)
            appNapActivity = nil
        }
    }

    private func setupPlannedBreakWatcher() {
        // Active timers check appointments on tick. A stopped timer only
        // needs a separate wake-up when the user has enabled appointments.
        plannedBreakTicker = settings.$plannedBreaks
            .combineLatest($isWorkModeActive)
            .map { breaks, active in !active && breaks.contains(where: \.isEnabled) }
            .removeDuplicates()
            .map { needed -> AnyPublisher<Date, Never> in
                guard needed else { return Empty().eraseToAnyPublisher() }
                return Timer.publish(every: 30, on: .main, in: .common)
                    .autoconnect().eraseToAnyPublisher()
            }
            .switchToLatest()
            .sink { [weak self] _ in
                self?.idleDetector.refreshEnvironmentState()
                self?.checkPlannedBreaks()
            }
    }

    private func setupIdleCallbacks() {
        idleDetector.onUserBecameIdle = { [weak self] in
            guard let self = self, self.isWorkModeActive else { return }
            if case .working = self.state {
                self.preIdleRemainingSeconds = self.timeRemaining
                self.preIdleNextBreakType = self.nextBreakType
                self.isGraceWaitingForTyping = false
                self.graceElapsedSeconds = 0
                self.lastWorkingTickDate = nil
                self.state = .idle
                self.updatePowerActivityAssertion()
            }
        }

        idleDetector.onUserReturnedFromIdle = { [weak self] idleDuration in
            guard let self = self, self.isWorkModeActive else { return }
            if case .paused = self.state {
                if let resumeDate = self.pauseResumeTime, self.nowProvider() >= resumeDate {
                    self.resume()
                }
                return
            }
            if case .idle = self.state {
                if self.pendingFreshCycleAfterBreakWhileAway {
                    self.pendingFreshCycleAfterBreakWhileAway = false
                    self.preIdleRemainingSeconds = nil
                    self.preIdleNextBreakType = nil
                    self.startWorkTimer()
                    return
                }

                if idleDuration >= 600 {
                    let prevRemaining = self.preIdleRemainingSeconds
                    self.resetCycle()
                    if let prev = prevRemaining {
                        self.preIdleRemainingSeconds = prev
                    }
                    self.notificationCenter.post(
                        name: .irisIdleCycleReset,
                        object: self,
                        userInfo: [
                            "idleSeconds": idleDuration,
                            "previousRemaining": prevRemaining ?? self.timeRemaining
                        ]
                    )
                } else {
                    if let restoredRemaining = self.preIdleRemainingSeconds {
                        self.timeRemaining = max(1, restoredRemaining)
                    }
                    if let restoredType = self.preIdleNextBreakType {
                        self.nextBreakType = restoredType
                    }
                    self.preIdleRemainingSeconds = nil
                    self.preIdleNextBreakType = nil
                    self.lastWorkingTickDate = self.nowProvider()
                    self.state = .working
                    self.updatePowerActivityAssertion()
                }
            }
        }

        idleDetector.onWakeOrUnlock = { [weak self] in
            self?.reconcileOnWakeOrUnlock()
        }
    }

    public func reconcileBreakIfNeeded() {
        reconcileOnWakeOrUnlock()
    }

    private func reconcileOnWakeOrUnlock() {
        let now = nowProvider()
        if case .inBreak(let type) = state {
            reconcileBreakProgress(type: type, now: now)
            return
        }
        if case .paused = state,
           let resumeDate = pauseResumeTime,
           now >= resumeDate,
           !idleDetector.isAwayFromScreen,
           !idleDetector.isUserIdle {
            resume()
        }
    }

    public func undoIdleCycleReset() {
        guard isWorkModeActive, let restored = preIdleRemainingSeconds else { return }
        let restoredType = preIdleNextBreakType ?? nextBreakType
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        pendingFreshCycleAfterBreakWhileAway = false
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        nextBreakType = restoredType
        let restoredDuration = max(10, restored)
        timeRemaining = restoredDuration
        currentWorkInterval = max(currentWorkInterval, restoredDuration)
        lastWorkingTickDate = nowProvider()
        state = .working
        updatePowerActivityAssertion()
    }

    public func startWorkMode() {
        isWorkModeActive = true
        startWorkTimer()
    }

    public func stopWorkMode() {
        let wasInBreak: Bool
        if case .inBreak = state {
            wasInBreak = true
        } else {
            wasInBreak = false
        }
        isWorkModeActive = false
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        breakEndDate = nil
        lastBreakHapticSecond = -1
        pendingFreshCycleAfterBreakWhileAway = false
        lastWorkingTickDate = nil
        wasWorkModeActiveBeforeBreak = true
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        ticker?.cancel()
        ticker = nil
        statsManager.flushIfDirty()
        state = .idle
        updatePowerActivityAssertion()
        onBreakEnded?()
        if wasInBreak {
            if enableSystemEffects {
                #if !IRIS_SANDBOX
                MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
                #endif
            }
            notificationCenter.post(name: .irisBreakEnded, object: self)
            if enableSystemEffects {
                BreakOverlayController.shared.dismissOverlay()
            }
        }
    }

    public func toggleWorkMode() {
        if isWorkModeActive {
            stopWorkMode()
        } else {
            startWorkMode()
        }
    }

    public func startWorkTimer() {
        ticker?.cancel()
        isWorkModeActive = true
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        breakEndDate = nil
        lastBreakHapticSecond = -1
        pendingFreshCycleAfterBreakWhileAway = false
        wasWorkModeActiveBeforeBreak = true
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        let interval = nextBreakInterval()
        timeRemaining = interval
        currentWorkInterval = interval
        lastWorkingTickDate = nowProvider()
        state = .working
        updatePowerActivityAssertion()

        // If display is already asleep or screen is locked when starting, immediately hold idle until active.
        idleDetector.refreshEnvironmentState()
        if idleDetector.isAwayFromScreen {
            preIdleRemainingSeconds = timeRemaining
            preIdleNextBreakType = nextBreakType
            lastWorkingTickDate = nil
            state = .idle
            updatePowerActivityAssertion()
        }

        if enableSystemEffects {
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }
    }

    private func nextBreakInterval() -> TimeInterval {
        let safeLongInterval = max(settings.longBreakInterval, settings.shortBreakInterval + 180)
        if totalWorkSecondsAccumulated + settings.shortBreakInterval >= safeLongInterval {
            nextBreakType = .longBreak
            return max(60, safeLongInterval - totalWorkSecondsAccumulated)
        } else {
            nextBreakType = .shortBreak
            return settings.shortBreakInterval
        }
    }

    private var lastCheckedPlannedBreakMinute: Date?

    private func checkPlannedBreaks() {
        guard !idleDetector.isAwayFromScreen && !idleDetector.isUserIdle else { return }
        guard settings.plannedBreaks.contains(where: \.isEnabled) else { return }
        let now = nowProvider()
        let calendar = POSIXDateFormatters.gregorianCalendar
        if let last = lastCheckedPlannedBreakMinute, calendar.isDate(now, equalTo: last, toGranularity: .minute) { return }
        // An appointment that falls during a pause or another break is skipped.
        lastCheckedPlannedBreakMinute = now
        if enableSystemEffects && OnboardingManager.shared.isPresenting { return }
        if case .inBreak = state { return }
        if case .paused = state { return }
        if enableSystemEffects && (settings.pauseOnCameraMic || settings.pauseOnScreenShare) {
            MeetingDetector.shared.checkStatus()
            if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        }

        let currentHM = POSIXDateFormatters.hhmm.string(from: now)

        let weekday = POSIXDateFormatters.gregorianCalendar.component(.weekday, from: now)
        let isoWeekday = weekday == 1 ? 7 : weekday - 1

        for pb in settings.plannedBreaks where pb.isEnabled {
            if pb.timeString == currentHM && pb.repeatDays.contains(isoWeekday) {
                let duration = TimeInterval(max(1, pb.durationMinutes) * 60)
                triggerBreak(type: .custom(duration: duration, title: pb.name))
                break
            }
        }
    }

    public func tick() {
        idleDetector.refreshEnvironmentState()

        let isCurrentlyInBreak: Bool
        if case .inBreak = state {
            isCurrentlyInBreak = true
        } else {
            isCurrentlyInBreak = false
        }
        guard isWorkModeActive || isCurrentlyInBreak else { return }

        if case .inBreak(let type) = state {
            reconcileBreakProgress(type: type, now: nowProvider())
            return
        }

        if idleDetector.isAwayFromScreen || idleDetector.isUserIdle {
            return
        }

        // Check for planned breaks when actively present at an unlocked display
        checkPlannedBreaks()
        if case .inBreak = state {
            return
        }

        // Check meeting detector if smart pause is enabled
        if enableSystemEffects {
            MeetingDetector.shared.checkStatus()
            if MeetingDetector.shared.isMeetingOrRecordingActive {
                if case .working = state {
                    isAutoPausedByMeeting = true
                    lastWorkingTickDate = nil
                    state = .paused(reason: MeetingDetector.shared.activeReason ?? "Meeting or Screen Sharing active")
                    updatePowerActivityAssertion()
                    return
                }
            } else if isAutoPausedByMeeting {
                isAutoPausedByMeeting = false
                if case .paused = state {
                    lastWorkingTickDate = nowProvider()
                    state = .working
                    updatePowerActivityAssertion()
                }
            }
        } else if isAutoPausedByMeeting {
            isAutoPausedByMeeting = false
            if case .paused = state {
                lastWorkingTickDate = nowProvider()
                state = .working
                updatePowerActivityAssertion()
            }
        }

        switch state {
        case .working:
            let now = nowProvider()
            let dt = lastWorkingTickDate.map { now.timeIntervalSince($0) } ?? 1.0
            let suspendThreshold: TimeInterval = 15.0
            if dt > suspendThreshold {
                // Silent suspension gap (>15s without a 1s tick): never log sleep duration as active screen work
                lastWorkingTickDate = now
                if dt >= 600 {
                    resetCycle()
                }
                return
            }

            lastWorkingTickDate = now
            let advanceSeconds = dt >= 1.5 ? min(10, Int(dt.rounded())) : 1
            for _ in 0..<advanceSeconds {
                guard case .working = state else { break }
                advanceWorkingOneSecond()
            }

        case .inBreak(let type):
            reconcileBreakProgress(type: type, now: nowProvider())

        case .paused, .idle:
            if let resumeDate = pauseResumeTime, nowProvider() >= resumeDate {
                resume()
            }
        }
    }

    private func advanceWorkingOneSecond() {
        totalWorkSecondsAccumulated += 1
        statsManager.addWorkTime(seconds: 1)

        if timeRemaining > 1 {
            timeRemaining -= 1
            if isGraceWaitingForTyping {
                isGraceWaitingForTyping = false
            }
            graceElapsedSeconds = 0
        } else if idleDetector.currentHIDIdleTime() < 1.8 && graceElapsedSeconds < 15 {
            // Typing-aware flow protection: wait up to 15s until brief typing pause
            timeRemaining = 0
            if !isGraceWaitingForTyping {
                isGraceWaitingForTyping = true
            }
            graceElapsedSeconds += 1
        } else {
            isGraceWaitingForTyping = false
            graceElapsedSeconds = 0
            triggerBreak(type: nextBreakType)
        }
    }

    private func reconcileBreakProgress(type: BreakType, now: Date) {
        let endDate = breakEndDate ?? now.addingTimeInterval(timeRemaining)
        let rawRemaining = endDate.timeIntervalSince(now)

        if rawRemaining <= 0.15 {
            let completedWhileAway = idleDetector.isAwayFromScreen || rawRemaining < -2.0
            finishBreak(type: type, completedWhileAway: completedWhileAway)
            return
        }

        let displaySeconds = min(currentBreakDuration, max(1.0, rawRemaining.rounded()))
        if timeRemaining != displaySeconds {
            timeRemaining = displaySeconds
        }

        let secInt = Int(displaySeconds)
        if enableSystemEffects && !idleDetector.isAwayFromScreen && secInt <= 3 && secInt >= 1 && secInt != lastBreakHapticSecond {
            lastBreakHapticSecond = secInt
            HapticFeedbackService.shared.countdownTick()
        }
    }

    public func triggerBreak(type: BreakType) {
        if case .inBreak = state {
            // Preserve pre-break work mode state across nested triggers
        } else {
            wasWorkModeActiveBeforeBreak = isWorkModeActive
        }
        isDemoBreak = false
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        pendingFreshCycleAfterBreakWhileAway = false
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        lastWorkingTickDate = nil
        lastBreakHapticSecond = -1

        let duration: TimeInterval
        switch type {
        case .shortBreak:
            duration = settings.shortBreakDuration
        case .longBreak:
            duration = settings.longBreakDuration
        case .custom(let customDuration, _):
            duration = customDuration
        }

        breakEndDate = nowProvider().addingTimeInterval(duration)
        timeRemaining = duration
        currentBreakDuration = duration
        state = .inBreak(type)
        updatePowerActivityAssertion()

        if enableSystemEffects && ticker == nil {
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }

        if enableSystemEffects {
            #if !IRIS_SANDBOX
            MediaPlaybackManager.shared.pauseMediaOnBreakStart()
            #endif
            AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
            HapticFeedbackService.shared.breakStarted()
        }
        onBreakStarted?(type)
        notificationCenter.post(name: .irisBreakStarted, object: self, userInfo: ["breakType": type])
    }

    /// Presents an isolated onboarding demo overlay that never alters stats or starts work mode afterwards.
    public func startDemoBreak(duration: TimeInterval = 5.0) {
        wasWorkModeActiveBeforeBreak = false
        isDemoBreak = true
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        pendingFreshCycleAfterBreakWhileAway = false
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        lastWorkingTickDate = nil
        lastBreakHapticSecond = -1
        breakEndDate = nowProvider().addingTimeInterval(duration)
        timeRemaining = duration
        currentBreakDuration = duration
        state = .inBreak(.shortBreak)
        updatePowerActivityAssertion()

        if enableSystemEffects && ticker == nil {
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }

        if enableSystemEffects {
            AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
            HapticFeedbackService.shared.breakStarted()
        }
        notificationCenter.post(name: .irisBreakStarted, object: self, userInfo: ["breakType": BreakType.shortBreak])
    }

    public func completeBreak(type: BreakType) {
        finishBreak(type: type, completedWhileAway: false)
    }

    private func finishBreak(type: BreakType, completedWhileAway: Bool) {
        breakEndDate = nil
        lastBreakHapticSecond = -1

        if isDemoBreak {
            isDemoBreak = false
            ticker?.cancel()
            ticker = nil
            state = .idle
            updatePowerActivityAssertion()
            if enableSystemEffects {
                if !completedWhileAway {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    HapticFeedbackService.shared.breakCompleted()
                }
                notificationCenter.post(name: .irisBreakEnded, object: self)
                BreakOverlayController.shared.dismissOverlay()
                OnboardingManager.shared.finishDemoBreak(skipped: false)
            } else {
                notificationCenter.post(name: .irisBreakEnded, object: self)
            }
            return
        }

        if enableSystemEffects {
            #if !IRIS_SANDBOX
            MediaPlaybackManager.shared.resumeMediaOnBreakEnd(resumePlayback: !completedWhileAway)
            #endif
            if !completedWhileAway {
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                HapticFeedbackService.shared.breakCompleted()
            }
        }
        statsManager.recordBreakCompleted()

        if case .longBreak = type {
            totalWorkSecondsAccumulated = 0
        }

        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        onBreakEnded?()
        notificationCenter.post(name: .irisBreakCompleted, object: self)
        notificationCenter.post(name: .irisBreakEnded, object: self)
        if enableSystemEffects {
            BreakOverlayController.shared.dismissOverlay()
        }

        if wasWorkModeActiveBeforeBreak {
            if idleDetector.isAwayFromScreen {
                pendingFreshCycleAfterBreakWhileAway = true
                isAutoPausedByMeeting = false
                pauseResumeTime = nil
                isGraceWaitingForTyping = false
                graceElapsedSeconds = 0
                lastWorkingTickDate = nil
                nextBreakType = .shortBreak
                timeRemaining = nextBreakInterval()
                currentWorkInterval = timeRemaining
                state = .idle
                updatePowerActivityAssertion()
            } else {
                startWorkTimer()
            }
        } else {
            stopWorkMode()
        }
    }

    public func skipBreak() {
        if enableSystemEffects {
            HapticFeedbackService.shared.buttonTap()
        }
        breakEndDate = nil
        lastBreakHapticSecond = -1
        pendingFreshCycleAfterBreakWhileAway = false

        if isDemoBreak {
            isDemoBreak = false
            ticker?.cancel()
            ticker = nil
            state = .idle
            updatePowerActivityAssertion()
            notificationCenter.post(name: .irisBreakEnded, object: self)
            if enableSystemEffects {
                BreakOverlayController.shared.dismissOverlay()
                OnboardingManager.shared.finishDemoBreak(skipped: true)
            }
            return
        }

        if enableSystemEffects {
            #if !IRIS_SANDBOX
            MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
            #endif
        }
        if case .inBreak(let breakType) = state {
            statsManager.recordBreakSkipped()
            if case .longBreak = breakType {
                totalWorkSecondsAccumulated = 0
            }
        }
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        onBreakEnded?()
        notificationCenter.post(name: .irisBreakSkipped, object: self)
        notificationCenter.post(name: .irisBreakEnded, object: self)
        if enableSystemEffects {
            BreakOverlayController.shared.dismissOverlay()
        }
        if wasWorkModeActiveBeforeBreak {
            startWorkTimer()
        } else {
            stopWorkMode()
        }
    }

    public func advanceSkipUpcomingBreak() {
        guard state == .working, settings.discipline != .strict else { return }
        if enableSystemEffects {
            HapticFeedbackService.shared.buttonTap()
        }
        statsManager.recordAdvanceSkip()
        if nextBreakType == .longBreak {
            totalWorkSecondsAccumulated = 0
        }
        onBreakEnded?()
        notificationCenter.post(name: .irisBreakSkipped, object: self)
        notificationCenter.post(name: .irisBreakEnded, object: self)
        startWorkTimer()
    }

    var canSnooze: Bool {
        // A standalone appointment must never start the recurring timer.
        (state == .working || (isTakingBreak && wasWorkModeActiveBeforeBreak))
            && !isDemoBreak && settings.discipline != .strict
            && settings.dailySnoozeLimit > statsManager.snoozesUsedToday
    }

    @discardableResult
    public func snoozeBreak(seconds: TimeInterval = 300) -> Bool {
        guard canSnooze, seconds.isFinite, seconds > 0, seconds <= 86400 else {
            if enableSystemEffects {
                HapticFeedbackService.shared.buttonTap()
            }
            return false
        }
        if enableSystemEffects {
            HapticFeedbackService.shared.buttonTap()
        }
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        breakEndDate = nil
        lastBreakHapticSecond = -1
        pendingFreshCycleAfterBreakWhileAway = false
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        statsManager.recordBreakSnoozed()

        let wasInBreak = isTakingBreak
        if case .inBreak(let active) = state {
            nextBreakType = active
        }
        if wasInBreak && enableSystemEffects {
            #if !IRIS_SANDBOX
            MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
            #endif
        }

        onBreakEnded?()
        notificationCenter.post(name: .irisBreakSnoozed, object: self)
        notificationCenter.post(name: .irisBreakEnded, object: self)
        if enableSystemEffects {
            BreakOverlayController.shared.dismissOverlay()
        }

        wasWorkModeActiveBeforeBreak = true
        isWorkModeActive = true
        lastWorkingTickDate = nowProvider()
        state = .working
        updatePowerActivityAssertion()

        // Retry the same break after the advertised delay, including during typing grace.
        if wasInBreak || timeRemaining <= 0 {
            timeRemaining = seconds
            currentWorkInterval = seconds
        } else {
            timeRemaining += seconds
            currentWorkInterval = max(currentWorkInterval + seconds, timeRemaining)
        }

        if enableSystemEffects {
            ticker?.cancel()
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }
        return true
    }

    public func pause(duration: TimeInterval? = nil, reason: String? = nil) {
        guard state == .working else { return }
        isAutoPausedByMeeting = false
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        breakEndDate = nil
        lastBreakHapticSecond = -1
        pendingFreshCycleAfterBreakWhileAway = false
        lastWorkingTickDate = nil
        if let duration = duration {
            pauseResumeTime = nowProvider().addingTimeInterval(duration)
        } else {
            pauseResumeTime = nil
        }
        state = .paused(reason: reason)
        updatePowerActivityAssertion()
        onBreakEnded?()
    }

    public func resume() {
        guard case .paused = state, !isAutoPausedByMeeting else { return }
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        lastWorkingTickDate = nowProvider()
        state = .working
        updatePowerActivityAssertion()
    }

    public func resetCycle() {
        totalWorkSecondsAccumulated = 0
        if isWorkModeActive {
            startWorkTimer()
        }
    }
}
