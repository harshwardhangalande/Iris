import Foundation
import Combine
import AppKit
import SwiftUI

public final class WellnessManager: ObservableObject {
    public static let shared = WellnessManager()

    @Published public var activeMicroNotification: String?
    @Published public var activeReminders: [WellnessReminderItem] = []

    private var cancellables = Set<AnyCancellable>()
    private var reminderWindow: NSWindow?
    private var dismissTimer: Timer?

    private var settingsCancellable: AnyCancellable?

    private init() {
        restartTimers()

        // Automatically reload timers when AppSettings are updated
        settingsCancellable = AppSettings.shared.objectWillChange
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.restartTimers()
            }
    }

    public func restartTimers() {
        cancellables.removeAll()

        let settings = AppSettings.shared

        // 1. Blink Timer
        if settings.blinkReminderEnabled {
            let interval = max(10.0, settings.blinkReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerBlinkReminder() }
                .store(in: &cancellables)
        }

        // 2. Posture Timer
        if settings.postureReminderEnabled {
            let interval = max(10.0, settings.postureReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerPostureReminder() }
                .store(in: &cancellables)
        }

        // 3. Water Timer
        if settings.waterReminderEnabled {
            let interval = max(10.0, settings.waterReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerWaterReminder() }
                .store(in: &cancellables)
        }

        // 4. Stretch Timer
        if settings.stretchReminderEnabled {
            let interval = max(10.0, settings.stretchReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerStretchReminder() }
                .store(in: &cancellables)
        }

        // 5. Deep Breath Timer
        if settings.deepBreathReminderEnabled {
            let interval = max(10.0, settings.deepBreathReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerDeepBreathReminder() }
                .store(in: &cancellables)
        }
    }

    public func triggerBlinkReminder() {
        AudioPlayerService.shared.playBlinkReminder()
        presentReminder(item: WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink"))
    }

    public func triggerPostureReminder() {
        AudioPlayerService.shared.playPostureReminder()
        presentReminder(item: WellnessReminderItem(title: "Check posture: relax shoulders", icon: "figure.walk", kind: "posture"))
    }

    public func triggerWaterReminder() {
        AudioPlayerService.shared.playBreakStart(theme: "bell")
        presentReminder(item: WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water"))
    }

    public func triggerStretchReminder() {
        AudioPlayerService.shared.playPostureReminder()
        presentReminder(item: WellnessReminderItem(title: "Stand up and stretch", icon: "figure.stand", kind: "stretch"))
    }

    public func triggerDeepBreathReminder() {
        AudioPlayerService.shared.playTick()
        presentReminder(item: WellnessReminderItem(title: "Take a deep breath", icon: "wind", kind: "breath"))
    }

    public func presentReminder(item: WellnessReminderItem) {
        if !activeReminders.contains(where: { $0.kind == item.kind }) {
            activeReminders.append(item)
        }
        activeMicroNotification = item.title

        showFloatingWindow()

        // Auto-dismiss: 3.5s for quick center orbs, 15s for interactive hold/stack
        let isOrb = AppSettings.shared.reminderAnimation == "orb" || item.kind == "blink" || item.kind == "posture"
        let dismissDuration: TimeInterval = isOrb ? 3.5 : 15.0

        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: dismissDuration, repeats: false) { [weak self] _ in
            self?.dismissAll()
        }
    }

    public func completeReminder(_ item: WellnessReminderItem) {
        activeReminders.removeAll { $0.id == item.id }
        if activeReminders.isEmpty {
            dismissAll()
        } else {
            showFloatingWindow()
        }
    }

    public func dismissAll() {
        activeReminders.removeAll()
        activeMicroNotification = nil
        dismissTimer?.invalidate()

        if let win = reminderWindow {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.3
                win.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                self?.reminderWindow?.orderOut(nil)
                self?.reminderWindow = nil
            })
        }
    }

    private func showFloatingWindow() {
        guard let screen = NSScreen.main else { return }

        let contentView = WellnessReminderFloatingView(
            items: activeReminders,
            onComplete: { [weak self] item in
                self?.completeReminder(item)
            },
            onDismissAll: { [weak self] in
                self?.dismissAll()
            }
        )

        let hostingView = NSHostingView(rootView: contentView)
        let fittingSize = hostingView.fittingSize
        let isOrb = AppSettings.shared.reminderAnimation == "orb" || activeReminders.contains(where: { $0.kind == "blink" || $0.kind == "posture" })
        let windowWidth: CGFloat = isOrb ? 240 : max(fittingSize.width + 40, 320)
        let windowHeight: CGFloat = isOrb ? 200 : max(fittingSize.height + 30, 80)

        let x = screen.frame.origin.x + (screen.frame.width - windowWidth) / 2
        let y = isOrb
            ? screen.frame.origin.y + (screen.frame.height - windowHeight) / 2 // Dead center of screen (Matches Iris video)
            : screen.frame.origin.y + (screen.frame.height - windowHeight - 120) // Top floating pill

        if let win = reminderWindow {
            win.contentView = hostingView
            win.setFrame(NSRect(x: x, y: y, width: windowWidth, height: windowHeight), display: true, animate: true)
            win.orderFrontRegardless()
            win.alphaValue = 1.0
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: x, y: y, width: windowWidth, height: windowHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.contentView = hostingView
        window.alphaValue = 0.0

        self.reminderWindow = window
        window.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            window.animator().alphaValue = 1.0
        }
    }
}
