import Foundation
import Combine
import AppKit

public extension Notification.Name {
    static let irisBreakStarted = Notification.Name("irisBreakStarted")
    static let irisBreakEnded = Notification.Name("irisBreakEnded")
    static let irisBreakSkipped = Notification.Name("irisBreakSkipped")
    static let irisBreakSnoozed = Notification.Name("irisBreakSnoozed")
    static let irisBreakCompleted = Notification.Name("irisBreakCompleted")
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

    public var onBreakStarted: ((BreakType) -> Void)?
    public var onBreakEnded: (() -> Void)?

    private var ticker: AnyCancellable?
    private var plannedBreakTicker: AnyCancellable?
    private var idleDetector: IdleDetector!
    private var settings = AppSettings.shared
    private var pauseResumeTime: Date?
    private var isAutoPausedByMeeting = false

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
                self.state = .idle
            }
        }

        idleDetector.onUserReturnedFromIdle = { [weak self] idleDuration in
            guard let self = self, self.isWorkModeActive else { return }
            if case .idle = self.state {
                if idleDuration >= 600 {
                    self.resetCycle()
                } else {
                    self.state = .working
                }
            }
        }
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
        ticker?.cancel()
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
        let now = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let currentHM = formatter.string(from: now)
        guard currentHM != lastCheckedPlannedBreakMinute else { return }
        lastCheckedPlannedBreakMinute = currentHM

        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now)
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
        guard isWorkModeActive else { return }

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
        }

        switch state {
        case .working:
            totalWorkSecondsAccumulated += 1
            StatsManager.shared.addWorkTime(seconds: 1)

            if timeRemaining > 1 {
                timeRemaining -= 1
            } else {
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

        MediaPlaybackManager.shared.pauseMediaOnBreakStart()
        AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
        HapticFeedbackService.shared.breakStarted()
        onBreakStarted?(type)
        NotificationCenter.default.post(name: .irisBreakStarted, object: self, userInfo: ["breakType": type])
    }

    public func completeBreak(type: BreakType) {
        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
        HapticFeedbackService.shared.breakCompleted()
        StatsManager.shared.recordBreakCompleted()

        if case .longBreak = type {
            totalWorkSecondsAccumulated = 0
        }

        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakCompleted, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()
        startWorkTimer()
    }

    public func skipBreak() {
        HapticFeedbackService.shared.buttonTap()
        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        if case .inBreak = state {
            StatsManager.shared.recordBreakSkipped()
        }
        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSkipped, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()
        startWorkTimer()
    }

    public func advanceSkipUpcomingBreak() {
        HapticFeedbackService.shared.buttonTap()
        StatsManager.shared.recordAdvanceSkip()
        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSkipped, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        startWorkTimer()
    }

    public func snoozeBreak(seconds: TimeInterval = 300) {
        HapticFeedbackService.shared.buttonTap()
        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
        if StatsManager.shared.remainingSnoozesToday > 0 {
            StatsManager.shared.recordBreakSnoozed()
        }

        let wasInBreak: Bool
        if case .inBreak = state {
            wasInBreak = true
        } else {
            wasInBreak = false
        }

        onBreakEnded?()
        NotificationCenter.default.post(name: .irisBreakSnoozed, object: self)
        NotificationCenter.default.post(name: .irisBreakEnded, object: self)
        BreakOverlayController.shared.dismissOverlay()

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
    }

    public func pause(duration: TimeInterval? = nil, reason: String? = nil) {
        if let duration = duration {
            pauseResumeTime = Date().addingTimeInterval(duration)
        } else {
            pauseResumeTime = nil
        }
        state = .paused(reason: reason)
        onBreakEnded?()
    }

    public func resume() {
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
