import AppKit
import SwiftUI

public final class BreakOverlayController {
    public static let shared = BreakOverlayController()

    private var overlayWindows: [NSWindow] = []

    private init() {
        NotificationCenter.default.addObserver(
            forName: .irisBreakStarted,
            object: nil,
            queue: .main
        ) { [weak self] notif in
            let breakType = (notif.userInfo?["breakType"] as? BreakType) ?? .shortBreak
            self?.presentOverlay(for: breakType)
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakEnded,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard case .working = TimerManager.shared.state else {
                if case .inBreak = TimerManager.shared.state { return }
                self?.dismissOverlay()
                return
            }
            self?.dismissOverlay()
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakSkipped,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            if case .inBreak = TimerManager.shared.state { return }
            self?.dismissOverlay()
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakSnoozed,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            if case .inBreak = TimerManager.shared.state { return }
            self?.dismissOverlay()
        }
    }

    public func presentOverlay(for breakType: BreakType) {
        dismissOverlay(animated: false)

        let started = Date()
        let primaryScreen = NSScreen.screens.first
        for screen in NSScreen.screens {
            let isPrimary = (screen == primaryScreen)
            let window = BreakOverlayWindow(
                contentRect: screen.localFullScreenRect,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            // Safe overlay level: below system modal/auth prompts (Touch ID / Keychain)
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.alphaValue = 0.0

            let contentView = BreakOverlayView(breakType: breakType, isPrimaryScreen: isPrimary,
                timer: .shared, settings: .shared, stats: .shared, started: started)
            window.contentView = NSHostingView(rootView: contentView)

            window.makeKeyAndOrderFront(nil)
            overlayWindows.append(window)

            // Animate fade in
            NSAnimationContext.runAnimationGroup { context in
                context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.5
                window.animator().alphaValue = 1.0
            }
        }
    }

    public func dismissOverlay(animated: Bool = true) {
        guard !overlayWindows.isEmpty else { return }

        let windowsToClose = overlayWindows
        overlayWindows.removeAll()

        // Unblock mouse and system interaction immediately
        for window in windowsToClose {
            window.ignoresMouseEvents = true
        }

        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                for window in windowsToClose {
                    window.animator().alphaValue = 0.0
                }
            }, completionHandler: {
                for window in windowsToClose {
                    window.orderOut(nil)
                }
            })
        } else {
            for window in windowsToClose {
                window.orderOut(nil)
            }
        }
    }
}

// Custom window that handles keyboard events (e.g. Escape key)
final class BreakOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    private static var lastEscapeTime: Date?

    override func keyDown(with event: NSEvent) {
        // Escape key code is 53
        if event.keyCode == 53 {
            // Onboarding demo break always exits cleanly on single Esc
            if TimerManager.shared.isDemoBreak {
                TimerManager.shared.skipBreak()
                BreakOverlayController.shared.dismissOverlay()
                return
            }

            // Emergency Escape Hatch (Command + Shift + Escape) works in all modes
            if event.modifierFlags.contains([.command, .shift]) {
                TimerManager.shared.skipBreak()
                BreakOverlayController.shared.dismissOverlay()
                return
            }

            let discipline = AppSettings.shared.discipline
            switch discipline {
            case .gentle:
                TimerManager.shared.skipBreak()
                BreakOverlayController.shared.dismissOverlay()
                return

            case .firm:
                let now = Date()
                if let last = Self.lastEscapeTime, now.timeIntervalSince(last) <= 0.8 {
                    Self.lastEscapeTime = nil
                    let action = AppSettings.shared.doubleEscapeAction
                    switch action {
                    case "snooze5m":
                        if TimerManager.shared.snoozeBreak(seconds: 300) {
                            BreakOverlayController.shared.dismissOverlay()
                        }
                    case "skip":
                        TimerManager.shared.skipBreak()
                        BreakOverlayController.shared.dismissOverlay()
                    default:
                        return
                    }
                    return
                } else {
                    Self.lastEscapeTime = now
                    // Require a second Escape press within 0.8s to skip/snooze
                    return
                }

            case .strict:
                // Strict mode: single Esc is disabled, ⌘⇧Esc emergency escape hatch works
                NSSound.beep()
                return
            }
        }
        super.keyDown(with: event)
    }
}
