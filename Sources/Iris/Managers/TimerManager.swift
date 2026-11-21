import Foundation
import Combine
import AppKit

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
    private var idleDetector: IdleDetector!
    private var settings = AppSettings.shared
    private var pauseResumeTime: Date?

    private init() {
        self.timeRemaining = settings.shortBreakInterval
        self.currentBreakDuration = settings.shortBreakInterval

        // Initialize Idle Detector
        self.idleDetector = IdleDetector(thresholdProvider: { [weak self] in
            self?.settings.idleThreshold ?? 180.0
        })

        setupIdleCallbacks()
        // Start initially stopped so user can launch it via "Start Iris"
        self.isWorkModeActive = false
        self.state = .idle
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
        isWorkModeActive = false
        ticker?.cancel()
        state = .idle
        onBreakEnded?()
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
        if totalWorkSecondsAccumulated + settings.shortBreakInterval >= settings.longBreakInterval {
            nextBreakType = .longBreak
            return max(60, settings.longBreakInterval - totalWorkSecondsAccumulated)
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
                triggerBreak(type: .longBreak)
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
                    state = .paused(reason: MeetingDetector.shared.activeReason ?? "Meeting or Screen Sharing active")
                    return
                }
            } else if case .paused(let reason) = state, reason != nil {
                state = .working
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
        let duration = (type == .shortBreak) ? settings.shortBreakDuration : ((type == .longBreak) ? settings.longBreakDuration : type.defaultDuration)
        timeRemaining = duration
        currentBreakDuration = duration

        AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
        onBreakStarted?(type)
    }

    public func completeBreak(type: BreakType) {
        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
        StatsManager.shared.recordBreakCompleted()

        if type == .longBreak {
            totalWorkSecondsAccumulated = 0
        }

        onBreakEnded?()
        startWorkTimer()
    }

    public func skipBreak() {
        guard case .inBreak = state else { return }
        StatsManager.shared.recordBreakSkipped()
        onBreakEnded?()
        startWorkTimer()
    }

    public func snoozeBreak(seconds: TimeInterval = 300) {
        guard StatsManager.shared.remainingSnoozesToday > 0 else { return }
        StatsManager.shared.recordBreakSnoozed()

        onBreakEnded?()
        state = .working
        timeRemaining = seconds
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
