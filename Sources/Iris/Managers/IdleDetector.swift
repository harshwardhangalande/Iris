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

    public init(thresholdProvider: @escaping () -> Double) {
        self.thresholdProvider = thresholdProvider
        startMonitoring()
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
