import AppKit
import SwiftUI

public final class BreakOverlayController {
    public static let shared = BreakOverlayController()

    private var overlayWindows: [NSWindow] = []

    private init() {
        TimerManager.shared.onBreakStarted = { [weak self] breakType in
            self?.presentOverlay(for: breakType)
        }

        TimerManager.shared.onBreakEnded = { [weak self] in
            self?.dismissOverlay()
        }
    }

    public func presentOverlay(for breakType: BreakType) {
        dismissOverlay(animated: false)

        for screen in NSScreen.screens {
            let window = BreakOverlayWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.alphaValue = 0.0

            let contentView = BreakOverlayView(breakType: breakType)
            window.contentView = NSHostingView(rootView: contentView)

            window.makeKeyAndOrderFront(nil)
            overlayWindows.append(window)

            // Animate fade in
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.5
                window.animator().alphaValue = 1.0
            }
        }
    }

    public func dismissOverlay(animated: Bool = true) {
        guard !overlayWindows.isEmpty else { return }

        let windowsToClose = overlayWindows
        overlayWindows.removeAll()

        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.4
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

    override func keyDown(with event: NSEvent) {
        // Escape key code is 53
        if event.keyCode == 53 {
            if AppSettings.shared.discipline == .gentle {
                TimerManager.shared.skipBreak()
                return
            }
        }
        super.keyDown(with: event)
    }
}
