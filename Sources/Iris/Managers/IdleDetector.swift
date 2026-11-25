import AppKit
import Foundation
import CoreGraphics
import Combine

public final class IdleDetector: ObservableObject {
    @Published public private(set) var currentIdleSeconds: Double = 0
    @Published public private(set) var isUserIdle: Bool = false

    private var timer: AnyCancellable?
    private let thresholdProvider: () -> Double
    public var onUserBecameIdle: (() -> Void)?
    public var onUserReturnedFromIdle: ((Double) -> Void)?

    private var idleStartTime: Date?
    private var sleepStartTime: Date?

    public init(thresholdProvider: @escaping () -> Double) {
        self.thresholdProvider = thresholdProvider
        observeWorkspaceSleepWake()
        startMonitoring()
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    private func observeWorkspaceSleepWake() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenSleep),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSystemWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleScreenSleep() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.sleepStartTime == nil {
                self.sleepStartTime = Date()
            }
            if !self.isUserIdle {
                self.isUserIdle = true
                self.idleStartTime = self.sleepStartTime
                self.onUserBecameIdle?()
            }
        }
    }

    @objc private func handleSystemWake() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let sleepDuration = self.sleepStartTime.map { Date().timeIntervalSince($0) } ?? 0
            self.sleepStartTime = nil
            if self.isUserIdle {
                let totalIdle = self.idleStartTime.map { Date().timeIntervalSince($0) } ?? sleepDuration
                self.isUserIdle = false
                self.idleStartTime = nil
                self.onUserReturnedFromIdle?(max(totalIdle, sleepDuration))
            } else if sleepDuration >= self.thresholdProvider() {
                self.onUserReturnedFromIdle?(sleepDuration)
            }
        }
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

    private func checkIdleState() {
        let idleSecs = Self.getHIDIdleTime()
        currentIdleSeconds = idleSecs
        let threshold = thresholdProvider()

        if idleSecs >= threshold {
            if !isUserIdle {
                isUserIdle = true
                idleStartTime = Date().addingTimeInterval(-idleSecs)
                onUserBecameIdle?()
            }
        } else {
            if isUserIdle {
                isUserIdle = false
                let totalIdle = idleStartTime != nil ? Date().timeIntervalSince(idleStartTime!) : idleSecs
                idleStartTime = nil
                onUserReturnedFromIdle?(totalIdle)
            }
        }
    }
}
