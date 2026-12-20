import AppKit
import Foundation
import CoreGraphics
import Combine

/// Captures live macOS activity and hardware display/lock state (injectable for deterministic unit tests).
public struct IdleEnvironmentProbe {
    public var hidIdleTime: () -> Double
    public var isScreenLocked: () -> Bool
    public var isDisplayAsleep: () -> Bool
    public var now: () -> Date

    public init(
        hidIdleTime: @escaping () -> Double,
        isScreenLocked: @escaping () -> Bool,
        isDisplayAsleep: @escaping () -> Bool,
        now: @escaping () -> Date = Date.init
    ) {
        self.hidIdleTime = hidIdleTime
        self.isScreenLocked = isScreenLocked
        self.isDisplayAsleep = isDisplayAsleep
        self.now = now
    }

    public static let live = IdleEnvironmentProbe(
        hidIdleTime: { IdleDetector.getHIDIdleTime() },
        isScreenLocked: { IdleDetector.isSessionScreenLocked() },
        isDisplayAsleep: { IdleDetector.areAllDisplaysAsleep() },
        now: { Date() }
    )
}

public final class IdleDetector: ObservableObject {
    @Published public private(set) var currentIdleSeconds: Double = 0
    @Published public private(set) var isUserIdle: Bool = false
    @Published public private(set) var isDisplayAsleep: Bool = false
    @Published public private(set) var isSystemAsleep: Bool = false
    @Published public private(set) var isScreenLocked: Bool = false
    @Published public private(set) var isSessionInactive: Bool = false

    public var isAwayFromScreen: Bool {
        isDisplayAsleep || isSystemAsleep || isScreenLocked || isSessionInactive
    }

    private var timer: AnyCancellable?
    private let thresholdProvider: () -> Double
    private let environmentProbe: IdleEnvironmentProbe
    private let observesSystemNotifications: Bool

    public var onUserBecameIdle: (() -> Void)?
    public var onUserReturnedFromIdle: ((Double) -> Void)?
    public var onWakeOrUnlock: (() -> Void)?

    private var idleStartTime: Date?
    private var displaySleepNotified = false
    private var systemSleepNotified = false
    private var screenLockNotified = false
    private var sessionInactiveNotified = false
    private var awayDueToEnvironment = false

    public init(
        thresholdProvider: @escaping () -> Double,
        environmentProbe: IdleEnvironmentProbe = .live,
        observeSystemNotifications: Bool = true,
        startMonitoringImmediately: Bool = true
    ) {
        self.thresholdProvider = thresholdProvider
        self.environmentProbe = environmentProbe
        self.observesSystemNotifications = observeSystemNotifications

        if observeSystemNotifications {
            observeWorkspaceAndLockEvents()
        }
        syncEnvironmentFlags()
        if startMonitoringImmediately {
            startMonitoring()
        }
    }

    deinit {
        if observesSystemNotifications {
            NSWorkspace.shared.notificationCenter.removeObserver(self)
            DistributedNotificationCenter.default().removeObserver(self)
        }
    }

    private func observeWorkspaceAndLockEvents() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenSleepNotification),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenWakeNotification),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSystemWillSleepNotification),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSystemDidWakeNotification),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSessionResignActiveNotification),
            name: NSWorkspace.sessionDidResignActiveNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSessionBecomeActiveNotification),
            name: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil
        )

        #if !IRIS_SANDBOX
        let distCenter = DistributedNotificationCenter.default()
        distCenter.addObserver(
            self,
            selector: #selector(handleDistributedScreenLocked),
            name: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil
        )
        distCenter.addObserver(
            self,
            selector: #selector(handleDistributedScreenUnlocked),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )
        #endif
    }

    private func runOnMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    @objc private func handleScreenSleepNotification() {
        runOnMain { [weak self] in self?.handleScreenSleep() }
    }

    @objc private func handleScreenWakeNotification() {
        runOnMain { [weak self] in self?.handleScreenWake() }
    }

    @objc private func handleSystemWillSleepNotification() {
        runOnMain { [weak self] in self?.handleSystemWillSleep() }
    }

    @objc private func handleSystemDidWakeNotification() {
        runOnMain { [weak self] in self?.handleSystemWake() }
    }

    @objc private func handleSessionResignActiveNotification() {
        runOnMain { [weak self] in self?.handleSessionResignActive() }
    }

    @objc private func handleSessionBecomeActiveNotification() {
        runOnMain { [weak self] in self?.handleSessionBecomeActive() }
    }

    @objc private func handleDistributedScreenLocked() {
        runOnMain { [weak self] in
            guard let self else { return }
            // Verify CGSession lock state to ignore spoofed distributed notifications
            guard self.environmentProbe.isScreenLocked() else { return }
            self.handleScreenLocked()
        }
    }

    @objc private func handleDistributedScreenUnlocked() {
        runOnMain { [weak self] in
            guard let self else { return }
            guard !self.environmentProbe.isScreenLocked() else { return }
            self.handleScreenUnlocked()
        }
    }

    public func handleScreenSleep() {
        displaySleepNotified = true
        enterEnvironmentAwayIfNeeded()
    }

    public func handleSystemWillSleep() {
        systemSleepNotified = true
        enterEnvironmentAwayIfNeeded()
    }

    public func handleScreenLocked() {
        screenLockNotified = true
        enterEnvironmentAwayIfNeeded()
    }

    public func handleSessionResignActive() {
        sessionInactiveNotified = true
        enterEnvironmentAwayIfNeeded()
    }

    public func handleScreenWake() {
        displaySleepNotified = false
        systemSleepNotified = false
        evaluateWakeOrUnlockReturn()
    }

    public func handleSystemWake() {
        systemSleepNotified = false
        if !environmentProbe.isDisplayAsleep() {
            displaySleepNotified = false
        }
        evaluateWakeOrUnlockReturn()
    }

    public func handleScreenUnlocked() {
        screenLockNotified = false
        sessionInactiveNotified = false
        systemSleepNotified = false
        if !environmentProbe.isDisplayAsleep() {
            displaySleepNotified = false
        }
        evaluateWakeOrUnlockReturn()
    }

    public func handleSessionBecomeActive() {
        sessionInactiveNotified = false
        systemSleepNotified = false
        if !environmentProbe.isDisplayAsleep() {
            displaySleepNotified = false
        }
        evaluateWakeOrUnlockReturn()
    }

    private func syncEnvironmentFlags() {
        let probeLocked = environmentProbe.isScreenLocked()
        if probeLocked {
            screenLockNotified = true
        } else if screenLockNotified && !probeLocked {
            // Self-heal if distributed unlock notification was dropped
            screenLockNotified = false
        }

        let probeDisplayAsleep = environmentProbe.isDisplayAsleep()
        let nextDisplayAsleep = displaySleepNotified || probeDisplayAsleep
        if isDisplayAsleep != nextDisplayAsleep {
            isDisplayAsleep = nextDisplayAsleep
        }
        if isSystemAsleep != systemSleepNotified {
            isSystemAsleep = systemSleepNotified
        }
        let nextScreenLocked = screenLockNotified || probeLocked
        if isScreenLocked != nextScreenLocked {
            isScreenLocked = nextScreenLocked
        }
        if isSessionInactive != sessionInactiveNotified {
            isSessionInactive = sessionInactiveNotified
        }
    }

    private func enterEnvironmentAwayIfNeeded() {
        awayDueToEnvironment = true
        syncEnvironmentFlags()
        if !isUserIdle {
            idleStartTime = idleStartTime ?? environmentProbe.now()
            isUserIdle = true
            onUserBecameIdle?()
        }
    }

    private func evaluateWakeOrUnlockReturn() {
        syncEnvironmentFlags()
        // Reconcile wall-clock break/pause timers before reporting idle return
        onWakeOrUnlock?()

        guard !isAwayFromScreen else { return }
        // If user entered idle strictly via HID inactivity (never slept/locked), require HID activity below threshold.
        if !awayDueToEnvironment && environmentProbe.hidIdleTime() >= thresholdProvider() {
            return
        }
        guard isUserIdle else {
            awayDueToEnvironment = false
            return
        }
        let totalIdle = idleStartTime.map { max(0, environmentProbe.now().timeIntervalSince($0)) } ?? currentIdleSeconds
        isUserIdle = false
        awayDueToEnvironment = false
        idleStartTime = nil
        onUserReturnedFromIdle?(totalIdle)
    }

    /// Synchronously polls hardware lock/display state so callers can gate work ticks cleanly.
    public func refreshEnvironmentState() {
        checkIdleState()
    }

    public func currentHIDIdleTime() -> Double {
        environmentProbe.hidIdleTime()
    }

    /// Returns idle time in seconds using sandbox-compliant CoreGraphics API
    public static func getHIDIdleTime() -> Double {
        if let eventType = CGEventType(rawValue: ~0) {
            let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: eventType)
            if seconds >= 0 {
                return seconds
            }
        }
        return 0
    }

    public static func isSessionScreenLocked() -> Bool {
        #if IRIS_SANDBOX
        // Only rely on workspace sleep and session events in this configuration.
        return false
        #else
        guard let dict = CGSessionCopyCurrentDictionary() as? [String: Any] else {
            return false
        }
        return (dict["CGSSessionScreenIsLocked"] as? Bool) ?? false
        #endif
    }

    public static func areAllDisplaysAsleep() -> Bool {
        var displayCount: UInt32 = 0
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: 16)
        let err = CGGetOnlineDisplayList(UInt32(displayIDs.count), &displayIDs, &displayCount)
        guard err == .success, displayCount > 0 else {
            return CGDisplayIsAsleep(CGMainDisplayID()) != 0
        }
        return displayIDs.prefix(Int(displayCount)).allSatisfy { CGDisplayIsAsleep($0) != 0 }
    }

    public func startMonitoring() {
        timer?.cancel()
        timer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.checkIdleState()
            }
    }

    public func stopMonitoring() {
        timer?.cancel()
        timer = nil
    }

    public func checkIdleState() {
        syncEnvironmentFlags()

        // While display/system is asleep or screen is locked, never allow HID checks to cancel idle state.
        if isAwayFromScreen {
            enterEnvironmentAwayIfNeeded()
            return
        }

        let idleSecs = environmentProbe.hidIdleTime()
        currentIdleSeconds = idleSecs
        let threshold = thresholdProvider()

        if idleSecs >= threshold {
            if !isUserIdle {
                awayDueToEnvironment = false
                isUserIdle = true
                idleStartTime = environmentProbe.now().addingTimeInterval(-idleSecs)
                onUserBecameIdle?()
            }
        } else {
            if isUserIdle {
                let totalIdle = idleStartTime != nil ? max(0, environmentProbe.now().timeIntervalSince(idleStartTime!)) : idleSecs
                isUserIdle = false
                awayDueToEnvironment = false
                idleStartTime = nil
                onUserReturnedFromIdle?(totalIdle)
            } else {
                awayDueToEnvironment = false
            }
        }
    }
}
