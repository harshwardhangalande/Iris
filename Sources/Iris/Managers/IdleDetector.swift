import Foundation
import IOKit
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

    public static func getHIDIdleTime() -> Double {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("IOHIDSystem")
        let result = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard result == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(iterator) }

        let entry = IOIteratorNext(iterator)
        guard entry != 0 else { return 0 }
        defer { IOObjectRelease(entry) }

        var dict: Unmanaged<CFMutableDictionary>?
        let kr = IORegistryEntryCreateCFProperties(entry, &dict, kCFAllocatorDefault, 0)
        guard kr == KERN_SUCCESS,
              let properties = dict?.takeRetainedValue() as? [String: Any],
              let nanoseconds = properties["HIDIdleTime"] as? NSNumber else {
            return 0
        }

        return nanoseconds.doubleValue / 1_000_000_000.0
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
