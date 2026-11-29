import AppKit
import Foundation

/// Provides Force Touch Trackpad Haptic Feedback for Iris
public final class HapticFeedbackService {
    public static let shared = HapticFeedbackService()

    private let performer = NSHapticFeedbackManager.defaultPerformer
    private var settings: AppSettings { AppSettings.shared }

    private init() {}

    /// Light button click / toggle / tap
    public func buttonTap() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.generic, performanceTime: .now)
        }
    }

    /// Stepping tab switch ("Now" <-> "Stats", segmented controls)
    public func tabSwitch() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.levelChange, performanceTime: .now)
        }
    }

    /// Stepping between dates (< and >)
    public func dateStep() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.levelChange, performanceTime: .now)
        }
    }

    /// Solid mechanical snap when a break begins
    public func breakStarted() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.alignment, performanceTime: .now)
        }
    }

    /// Heartbeat double-pulse celebration when a break successfully completes
    public func breakCompleted() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.performer.perform(.alignment, performanceTime: .now)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                self?.performer.perform(.alignment, performanceTime: .now)
            }
        }
    }

    /// Subtle countdown notch on final 3-2-1 seconds of a break
    public func countdownTick() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.levelChange, performanceTime: .now)
        }
    }

    /// Gentle alert tap when a wellness reminder triggers (Blink, Water, Posture)
    public func wellnessAlert() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.generic, performanceTime: .now)
        }
    }

    /// Crisp tactile tick synced to the inner orb pop peak (~0.6s)
    public func orbPopTick() {
        guard settings.trackpadHapticsEnabled && settings.orbPopHapticEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.performer.perform(.alignment, performanceTime: .now)
        }
    }

    /// Celebration burst
    public func celebrationBurst() {
        guard settings.trackpadHapticsEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.performer.perform(.alignment, performanceTime: .now)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
                self?.performer.perform(.levelChange, performanceTime: .now)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
                    self?.performer.perform(.alignment, performanceTime: .now)
                }
            }
        }
    }
}
