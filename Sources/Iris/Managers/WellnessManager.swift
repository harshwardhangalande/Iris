import Foundation
import Combine
import AppKit

public final class WellnessManager: ObservableObject {
    public static let shared = WellnessManager()

    @Published public var activeMicroNotification: String?

    private var blinkTimer: AnyCancellable?
    private var postureTimer: AnyCancellable?
    private var dismissTimer: Timer?

    private init() {
        restartTimers()
    }

    public func restartTimers() {
        blinkTimer?.cancel()
        postureTimer?.cancel()

        let settings = AppSettings.shared

        if settings.blinkReminderEnabled && settings.blinkReminderInterval > 0 {
            blinkTimer = Timer.publish(every: settings.blinkReminderInterval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.triggerBlinkReminder()
                }
        }

        if settings.postureReminderEnabled && settings.postureReminderInterval > 0 {
            postureTimer = Timer.publish(every: settings.postureReminderInterval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    self?.triggerPostureReminder()
                }
        }
    }

    public func triggerBlinkReminder() {
        AudioPlayerService.shared.playBlinkReminder()
        showNotification(text: "👁️ Blink your eyes gently")
    }

    public func triggerPostureReminder() {
        AudioPlayerService.shared.playPostureReminder()
        showNotification(text: "🧘 Check your posture: sit tall & relax shoulders")
    }

    private func showNotification(text: String) {
        activeMicroNotification = text
        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: false) { [weak self] _ in
            self?.activeMicroNotification = nil
        }
    }
}
