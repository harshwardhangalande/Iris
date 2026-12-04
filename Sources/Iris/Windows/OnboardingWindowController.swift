import AppKit
import SwiftUI

final class OnboardingWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        OnboardingManager.shared.requestSkipWithConfirmation()
    }
}

public final class OnboardingWindowController: NSObject, NSWindowDelegate {
    public static let shared = OnboardingWindowController()

    private var window: OnboardingWindow?
    private var localKeyMonitor: Any?

    private override init() {
        super.init()
    }

    public func showWindow() {
        if let existing = window {
            existing.center()
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let size = NSSize(width: 580, height: 500)
        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 24
        effect.layer?.masksToBounds = true
        effect.layer?.borderWidth = 0.75
        effect.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor

        let rootView = OnboardingShellView(manager: OnboardingManager.shared)
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.view.frame = effect.bounds
        hostingController.view.autoresizingMask = [.width, .height]
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        hostingController.view.layer?.isOpaque = false
        effect.addSubview(hostingController.view)

        let win = OnboardingWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.title = OnboardingStrings.windowTitle
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.level = .floating
        win.isMovableByWindowBackground = true
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        win.contentView = effect
        win.center()
        win.delegate = self

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        win.alphaValue = 0.0
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.22
                win.animator().alphaValue = 1.0
            }
        } else {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.34
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                win.animator().alphaValue = 1.0
            }
        }

        self.window = win
        installKeyboardMonitor()
    }

    public func hideTemporarilyForDemo() {
        window?.orderOut(nil)
        MenuBarSpotlightController.shared.endSpotlight()
    }

    public func revealAfterDemo() {
        guard OnboardingManager.shared.isPresenting else { return }
        if let win = window {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            if OnboardingManager.shared.currentStep == .findIris {
                MenuBarSpotlightController.shared.beginSpotlight()
            }
        }
    }

    public func closeWindow() {
        removeKeyboardMonitor()
        MenuBarSpotlightController.shared.endSpotlight()
        guard let win = window else { return }
        self.window = nil
        win.contentView = nil
        win.orderOut(nil)
    }

    public func windowWillClose(_ notification: Notification) {
        if let closing = notification.object as? NSWindow, closing === window {
            removeKeyboardMonitor()
            self.window = nil
            closing.contentView = nil
            OnboardingManager.shared.handleWindowDismissedAbruptly()
        }
    }

    private func installKeyboardMonitor() {
        removeKeyboardMonitor()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let win = self.window, win.isKeyWindow else { return event }
            let mgr = OnboardingManager.shared
            guard !mgr.isRunningDemoBreak else { return event }

            // Esc opens Skip confirmation
            if event.keyCode == 53 {
                if mgr.isShowingSkipConfirmation {
                    mgr.isShowingSkipConfirmation = false
                } else {
                    mgr.requestSkipWithConfirmation()
                }
                return nil
            }

            // Return / Enter advances to next step cleanly when dialog not open
            if (event.keyCode == 36 || event.keyCode == 76), !mgr.isShowingSkipConfirmation {
                mgr.goNext()
                return nil
            }
            return event
        }
    }

    private func removeKeyboardMonitor() {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }
}
