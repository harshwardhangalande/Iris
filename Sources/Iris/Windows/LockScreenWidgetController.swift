import AppKit
import SwiftUI
import Combine

/// A non-activating, non-key status panel that never steals focus or intercepts input
final class NonInteractiveStatusPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

public final class LockScreenWidgetController: ObservableObject {
    public static let shared = LockScreenWidgetController()

    @Published public private(set) var isPreviewActive: Bool = false

    private var widgetWindows: [NSWindow] = []
    private var previewAutoDismissWorkItem: DispatchWorkItem?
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
            selector: #selector(handleScreenUnlocked(_:)),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )

        // Also observe standard NSWorkspace session & screen sleep notifications
        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenLocked(_:)),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenUnlocked(_:)),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenLocked(_:)),
            name: NSWorkspace.sessionDidResignActiveNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleScreenUnlocked(_:)),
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

    @objc private func handleScreenLocked(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            TimerManager.shared.reconcileBreakIfNeeded()
            guard AppSettings.shared.lockScreenWidgetEnabled else { return }
            // Verify real CGSession lock state (or physical sleep) to ignore spoofed distributed notifications
            if notification.name == NSNotification.Name("com.apple.screenIsLocked") {
                guard IdleDetector.isSessionScreenLocked() else { return }
            }
            if case .inBreak = TimerManager.shared.state {
                self.presentWidget(isPreview: false)
            }
        }
    }

    @objc private func handleScreenUnlocked(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            TimerManager.shared.reconcileBreakIfNeeded()
            if notification.name == NSNotification.Name("com.apple.screenIsUnlocked"),
               IdleDetector.isSessionScreenLocked() {
                return
            }
            // Keep the lock screen break pill visible if a notification lights the display while still locked
            if notification.name == NSWorkspace.screensDidWakeNotification,
               IdleDetector.isSessionScreenLocked(),
               case .inBreak = TimerManager.shared.state {
                return
            }
            self.dismissWidget()
        }
    }

    public func togglePreview() {
        if isPreviewActive {
            dismissWidget()
        } else {
            presentPreview()
        }
    }

    public func presentPreview(duration: TimeInterval = 6.0) {
        isPreviewActive = true
        presentWidget(isPreview: true)

        previewAutoDismissWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.dismissWidget()
        }
        previewAutoDismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }

    public func presentWidget(isPreview: Bool = false) {
        dismissWidget(keepPreviewState: isPreview)

        let settings = AppSettings.shared
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let contentView = LockScreenPillView(isPreview: isPreview) { [weak self] in
            self?.dismissWidget()
        }
        let hostingView = NSHostingView(rootView: contentView)
        let size = hostingView.fittingSize
        let width: CGFloat = max(size.width + 30, 240)
        let height: CGFloat = 48

        let x = screen.frame.origin.x + (screen.frame.width - width) / 2
        // Positioned under macOS big lock screen clock
        let defaultY = screen.frame.origin.y + (screen.frame.height * 0.58)
        let y = defaultY + CGFloat(settings.lockScreenVerticalOffset)
        let globalRect = NSRect(x: x, y: y, width: width, height: height)

        let window = NonInteractiveStatusPanel(
            contentRect: screen.localContentRect(forGlobalRect: globalRect),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: screen
        )

        // Safe level that doesn't obscure system alerts or steal focus
        window.level = (settings.lockScreenOverScreenSaver && !isPreview) ? .screenSaver : .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        // In preview mode, allow clicking the pill to close it; in real lock mode, pass clicks to lock screen
        window.ignoresMouseEvents = !isPreview
        window.contentView = hostingView
        window.alphaValue = 0.0

        // Security fix: Use orderFrontRegardless() instead of makeKeyAndOrderFront()
        window.orderFrontRegardless()
        widgetWindows.append(window)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            window.animator().alphaValue = 1.0
        }
    }

    public func dismissWidget(keepPreviewState: Bool = false) {
        previewAutoDismissWorkItem?.cancel()
        previewAutoDismissWorkItem = nil
        if !keepPreviewState {
            isPreviewActive = false
        }

        let windows = widgetWindows
        widgetWindows.removeAll()
        for w in windows {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                w.animator().alphaValue = 0.0
            }, completionHandler: {
                w.orderOut(nil)
            })
        }
    }
}

public struct LockScreenPillView: View {
    @ObservedObject var timer = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared
    var isPreview: Bool = false
    var onDismiss: (() -> Void)? = nil

    private var formattedTime: String {
        let seconds = Int(timer.timeRemaining)
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    private var activeBreakType: BreakType {
        if case .inBreak(let type) = timer.state {
            return type
        }
        return timer.nextBreakType
    }

    public var body: some View {
        Button(action: {
            if isPreview {
                onDismiss?()
            }
        }) {
            HStack(spacing: 8) {
                Image(systemName: activeBreakType == .shortBreak ? "eye.fill" : "cup.and.saucer.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)

                Text("\(activeBreakType.title) • \(formattedTime)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                if isPreview {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white.opacity(0.65))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(
                ZStack {
                    if settings.lockScreenLiquidGlass {
                        VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, alpha: 0.95)
                            .clipShape(Capsule())
                        Capsule()
                            .fill(Color(red: 0.13, green: 0.13, blue: 0.15).opacity(0.42))
                        Capsule()
                            .fill(LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    } else {
                        Capsule().fill(Color.black.opacity(0.85))
                    }
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.48), Color.white.opacity(0.15), Color.white.opacity(0.26)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(0.35), radius: 14, y: 6)
        }
        .buttonStyle(.plain)
    }
}
