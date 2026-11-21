import AppKit
import SwiftUI
import Combine

import AppKit
import SwiftUI
import Combine

/// A non-activating, non-key status panel that never steals focus or intercepts input
final class NonInteractiveStatusPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

public final class LockScreenWidgetController {
    public static let shared = LockScreenWidgetController()

    private var widgetWindows: [NSWindow] = []
    private var cancellables = Set<AnyCancellable>()

    private init() {
        // Observe Lock Screen Notifications (Distributed)
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleScreenLocked),
            name: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil
        )

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleScreenUnlocked),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )

        // Also observe standard NSWorkspace session & screen sleep notifications
        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenLocked),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenUnlocked),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenLocked),
            name: NSWorkspace.sessionDidResignActiveNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenUnlocked),
            name: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil
        )

        // Observe timer state
        TimerManager.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                if case .inBreak = state {
                    // Break active
                } else {
                    self?.dismissWidget()
                }
            }
            .store(in: &cancellables)
    }

    @objc private func handleScreenLocked() {
        guard AppSettings.shared.lockScreenWidgetEnabled else { return }
        if case .inBreak = TimerManager.shared.state {
            presentWidget()
        }
    }

    @objc private func handleScreenUnlocked() {
        dismissWidget()
    }

    public func presentWidget() {
        dismissWidget()

        let settings = AppSettings.shared
        guard let screen = NSScreen.main else { return }

        let contentView = LockScreenPillView()
        let hostingView = NSHostingView(rootView: contentView)
        let size = hostingView.fittingSize
        let width: CGFloat = max(size.width + 30, 240)
        let height: CGFloat = 48

        let x = screen.frame.origin.x + (screen.frame.width - width) / 2
        // Positioned under macOS big lock screen clock
        let defaultY = screen.frame.origin.y + (screen.frame.height * 0.58)
        let y = defaultY + CGFloat(settings.lockScreenVerticalOffset)

        let window = NonInteractiveStatusPanel(
            contentRect: NSRect(x: x, y: y, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: screen
        )

        // Safe level that doesn't obscure system alerts or steal focus
        window.level = settings.lockScreenOverScreenSaver ? .screenSaver : .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.ignoresMouseEvents = true // Security fix: pass all keystrokes and clicks through to macOS lock UI
        window.contentView = hostingView
        window.alphaValue = 0.0

        // Security fix: Use orderFrontRegardless() instead of makeKeyAndOrderFront()
        window.orderFrontRegardless()
        widgetWindows.append(window)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.4
            window.animator().alphaValue = 1.0
        }
    }

    public func dismissWidget() {
        let windows = widgetWindows
        widgetWindows.removeAll()
        for w in windows {
            w.orderOut(nil)
        }
    }
}

public struct LockScreenPillView: View {
    @ObservedObject var timer = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared

    private var formattedTime: String {
        let seconds = Int(timer.timeRemaining)
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: timer.nextBreakType == .shortBreak ? "eye.fill" : "cup.and.saucer.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)

            Text("\(timer.nextBreakType.title) • \(formattedTime)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(settings.lockScreenLiquidGlass ? Color.white.opacity(0.18) : Color.black.opacity(0.75))
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 10, y: 4)
    }
}
