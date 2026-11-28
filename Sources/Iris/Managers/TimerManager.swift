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
    @Published public private(set) var currentBreakDuration: TimeInterval = 0
    @Published public private(set) var totalWorkSecondsAccumulated: TimeInterval = 0
    @Published public private(set) var nextBreakType: BreakType = .shortBreak
    @Published public private(set) var isGraceWaitingForTyping: Bool = false
    @Published public private(set) var isDemoBreak: Bool = false

    public var onBreakStarted: ((BreakType) -> Void)?
    public var onBreakEnded: (() -> Void)?

    private var ticker: AnyCancellable?
    private var plannedBreakTicker: AnyCancellable?
    private var idleDetector: IdleDetector!
    private var settings = AppSettings.shared
    private var pauseResumeTime: Date?
    private var isAutoPausedByMeeting = false
    private var wasWorkModeActiveBeforeBreak = true
    private var graceElapsedSeconds: Int = 0
    private var preIdleRemainingSeconds: TimeInterval?
    private var preIdleNextBreakType: BreakType?

    private init() {
        self.timeRemaining = settings.shortBreakInterval
        self.currentBreakDuration = settings.shortBreakInterval

        // Initialize Idle Detector
        self.idleDetector = IdleDetector(thresholdProvider: { [weak self] in
            self?.settings.idleThreshold ?? 180.0
        })

        setupIdleCallbacks()
        setupPlannedBreakWatcher()

        // Start initially stopped so user can launch it via "Start Iris"
        self.isWorkModeActive = false
        self.state = .idle
    }

    private func setupPlannedBreakWatcher() {
        // Runs independently every 30s so fixed scheduled breaks fire even when work mode is stopped
        plannedBreakTicker = Timer.publish(every: 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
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
                self.state = .idle
            }
        }

        idleDetector.onUserReturnedFromIdle = { [weak self] idleDuration in
            guard let self = self, self.isWorkModeActive else { return }
            if case .idle = self.state {
                if idleDuration >= 600 {
                    let prevRemaining = self.preIdleRemainingSeconds
                    self.resetCycle()
                    if let prev = prevRemaining {
                        self.preIdleRemainingSeconds = prev
                    }
                    NotificationCenter.default.post(
                        name: .irisIdleCycleReset,
                        object: self,
                        userInfo: [
                            "idleSeconds": idleDuration,
                            "previousRemaining": prevRemaining ?? self.timeRemaining
                        ]
                    )
                } else {
                    self.preIdleRemainingSeconds = nil
                    self.preIdleNextBreakType = nil
                    self.state = .working
                }
            }
        }
    }

    public func undoIdleCycleReset() {
        guard isWorkModeActive, let restored = preIdleRemainingSeconds else { return }
        let restoredType = preIdleNextBreakType ?? nextBreakType
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        nextBreakType = restoredType
        timeRemaining = max(10, restored)
        state = .working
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
        wasWorkModeActiveBeforeBreak = true
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        ticker?.cancel()
        ticker = nil
        state = .idle
        onBreakEnded?()
        if wasInBreak {
            MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
            NotificationCenter.default.post(name: .irisBreakEnded, object: self)
            BreakOverlayController.shared.dismissOverlay()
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
        wasWorkModeActiveBeforeBreak = true
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        state = .working
        timeRemaining = nextBreakInterval()

        ticker = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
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

    private var lastCheckedPlannedBreakMinute: String = ""

    private func checkPlannedBreaks() {
        guard !OnboardingManager.shared.isPresenting else { return }
        if case .inBreak = state { return }
        if settings.pauseOnCameraMic || settings.pauseOnScreenShare {
            MeetingDetector.shared.checkStatus()
            if MeetingDetector.shared.isMeetingOrRecordingActive { return }
        }

        let now = Date()
        let currentHM = POSIXDateFormatters.hhmm.string(from: now)
        guard currentHM != lastCheckedPlannedBreakMinute else { return }
        lastCheckedPlannedBreakMinute = currentHM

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

    private func tick() {
        let isCurrentlyInBreak: Bool
        if case .inBreak = state {
            isCurrentlyInBreak = true
        } else {
            isCurrentlyInBreak = false
        }
        guard isWorkModeActive || isCurrentlyInBreak else { return }

        // Check for planned breaks
        checkPlannedBreaks()

        // Check meeting detector if smart pause is enabled
        if settings.pauseOnCameraMic || settings.pauseOnScreenShare {
            MeetingDetector.shared.checkStatus()
            if MeetingDetector.shared.isMeetingOrRecordingActive {
                if case .working = state {
                    isAutoPausedByMeeting = true
                    state = .paused(reason: MeetingDetector.shared.activeReason ?? "Meeting or Screen Sharing active")
                    return
                }
            } else if isAutoPausedByMeeting {
                isAutoPausedByMeeting = false
                if case .paused = state {
                    state = .working
                }
            }
        } else if isAutoPausedByMeeting {
            isAutoPausedByMeeting = false
            if case .paused = state {
                state = .working
            }
        }

        switch state {
        case .working:
            totalWorkSecondsAccumulated += 1
            StatsManager.shared.addWorkTime(seconds: 1)

            if timeRemaining > 1 {
                timeRemaining -= 1
                if isGraceWaitingForTyping {
                    isGraceWaitingForTyping = false
                }
                graceElapsedSeconds = 0
            } else if IdleDetector.getHIDIdleTime() < 1.8 && graceElapsedSeconds < 15 {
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

        case .inBreak(let type):
            if timeRemaining > 1 {
                timeRemaining -= 1
                if timeRemaining <= 3 && timeRemaining >= 1 {
                    HapticFeedbackService.shared.countdownTick()
                }
            } else {
                completeBreak(type: type)
            }

        case .paused, .idle:
            if let resumeDate = pauseResumeTime, Date() >= resumeDate {
                resume()
            }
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
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        preIdleRemainingSeconds = nil
        preIdleNextBreakType = nil
        state = .inBreak(type)
        let duration: TimeInterval
        switch type {
        case .shortBreak:
            duration = settings.shortBreakDuration
        case .longBreak:
            duration = settings.longBreakDuration
        case .custom(let customDuration, _):
            duration = customDuration
        }

        timeRemaining = duration
        currentBreakDuration = duration

        if ticker == nil {
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }

        MediaPlaybackManager.shared.pauseMediaOnBreakStart()
        AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
        MascotAudioCuePlayer.shared.playIfAllowed(event: .breakStart, character: settings.activeMascot, delay: 0.18)
        HapticFeedbackService.shared.breakStarted()
        onBreakStarted?(type)
        NotificationCenter.default.post(name: .irisBreakStarted, object: self, userInfo: ["breakType": type])
    }

    /// Presents an isolated onboarding demo overlay that never alters stats or starts work mode afterwards.
    public func startDemoBreak(duration: TimeInterval = 5.0) {
        wasWorkModeActiveBeforeBreak = false
        isDemoBreak = true
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        state = .inBreak(.shortBreak)
        timeRemaining = duration
        currentBreakDuration = duration

        if ticker == nil {
            ticker = Timer.publish(every: 1.0, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.tick()
                }
        }

        AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
        HapticFeedbackService.shared.breakStarted()
        NotificationCenter.default.post(name: .irisBreakStarted, object: self, userInfo: ["breakType": BreakType.shortBreak])
    }

    public func completeBreak(type: BreakType) {
        if isDemoBreak {
            isDemoBreak = false
            ticker?.cancel()
            ticker = nil
            state = .idle
            AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
            HapticFeedbackService.shared.breakCompleted()
            NotificationCenter.default.post(name: .irisBreakEnded, object: self)
            BreakOverlayController.shared.dismissOverlay()
            OnboardingManager.shared.finishDemoBreak(skipped: false)
            return
        }

        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
        HapticFeedbackService.shared.breakCompleted()
        StatsManager.shared.recordBreakCompleted()
        SpecialtyMasteryStore.shared.recordBreakCompletion(type: type)

        let breaksToday = StatsManager.shared.todayStats.breaksCompleted
        let streakDays = StatsManager.shared.currentStreakDays
        let finaleSituation = ContextualCopyEngine.shared.finaleSituation(
            breaksToday: breaksToday,
            dailyGoal: settings.dailyBreakGoal,
            streakDays: streakDays
        )
        let cueEvent: MascotAudioCuePlayer.CueEvent = (finaleSituation == .streakMilestone || finaleSituation == .goalHit)
            ? .streakMilestone
            : .breakComplete
        MascotAudioCuePlayer.shared.playIfAllowed(event: cueEvent, character: settings.activeMascot, delay: 0.14)

        if case .longBreak = type {
            totalWorkSecondsAccumulated = 0
        }

        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakCompleted, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()
        if wasWorkModeActiveBeforeBreak {
            startWorkTimer()
        } else {
            stopWorkMode()
        }
    }

    public func skipBreak() {
        HapticFeedbackService.shared.buttonTap()
        if isDemoBreak {
            isDemoBreak = false
            ticker?.cancel()
            ticker = nil
            state = .idle
            NotificationCenter.default.post(name: .irisBreakEnded, object: self)
            BreakOverlayController.shared.dismissOverlay()
            OnboardingManager.shared.finishDemoBreak(skipped: true)
            return
        }

        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        if case .inBreak(let breakType) = state {
            StatsManager.shared.recordBreakSkipped()
            if case .longBreak = breakType {
                totalWorkSecondsAccumulated = 0
            }
        }
        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSkipped, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()
        if wasWorkModeActiveBeforeBreak {
            startWorkTimer()
        } else {
            stopWorkMode()
        }
    }

    public func advanceSkipUpcomingBreak() {
        HapticFeedbackService.shared.buttonTap()
        StatsManager.shared.recordAdvanceSkip()
        if nextBreakType == .longBreak {
            totalWorkSecondsAccumulated = 0
        }
        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSkipped, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        startWorkTimer()
    }

    @discardableResult
    public func snoozeBreak(seconds: TimeInterval = 300) -> Bool {
        guard StatsManager.shared.remainingSnoozesToday > 0 else {
            HapticFeedbackService.shared.buttonTap()
            return false
        }
        HapticFeedbackService.shared.buttonTap()
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        StatsManager.shared.recordBreakSnoozed()

        let wasInBreak: Bool
        if case .inBreak = state {
            wasInBreak = true
        } else {
            wasInBreak = false
        }
        if wasInBreak {
            MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        }

        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSnoozed, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()

        wasWorkModeActiveBeforeBreak = true
        isWorkModeActive = true
        state = .working

        if wasInBreak {
            // When snoozing from a break overlay, add 5m to the initial break interval (e.g. 20m initial + 5m = 25m)
            timeRemaining = nextBreakInterval() + seconds
        } else {
            // When snoozing during active work, add +5m to current remaining time (e.g. 20m initial + 5m = 25m)
            if timeRemaining > 0 {
                timeRemaining += seconds
            } else {
                timeRemaining = nextBreakInterval() + seconds
            }
        }

        ticker?.cancel()
        ticker = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
            }
        return true
    }

    public func pause(duration: TimeInterval? = nil, reason: String? = nil) {
        isAutoPausedByMeeting = false
        isGraceWaitingForTyping = false
        graceElapsedSeconds = 0
        if let duration = duration {
            pauseResumeTime = Date().addingTimeInterval(duration)
        } else {
            pauseResumeTime = nil
        }
        state = .paused(reason: reason)
        onBreakEnded?()
    }

    public func resume() {
        isAutoPausedByMeeting = false
        pauseResumeTime = nil
        state = .working
    }

    public func resetCycle() {
        totalWorkSecondsAccumulated = 0
        if isWorkModeActive {
            startWorkTimer()
        }
    }
}
