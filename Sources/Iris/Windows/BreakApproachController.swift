import AppKit
import SwiftUI
import Combine

private final class FlightPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(atDisplayEdge: Bool = false) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        // Paint the bottom pixels even when the Dock is visible. Keep the capsule
        // and pointer countdown at the normal floating level.
        level = atDisplayEdge
            ? NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
            : .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = IrisDesign.Approach.panelBackground
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
    }

    func display(_ view: ApproachView, frame: CGRect) {
        if self.frame != frame { setFrame(frame, display: false) }
        if let host = contentView as? NSHostingView<ApproachView> {
            host.rootView = view
        } else {
            let host = NSHostingView(rootView: view)
            host.sizingOptions = []
            contentView = host
        }
        if !isVisible { orderFrontRegardless() }
    }
}

@MainActor
final class BreakApproachController: ObservableObject {
    static let shared = BreakApproachController()
    @Published private(set) var isPreviewing = false
    private typealias Style = IrisDesign.Approach
    private var stripHidden = false
    private var lastMenuFrame: Int?
    private var strip: FlightPanel?
    private var badge: FlightPanel?
    private var animation: Timer?
    private var live: FlightReading?
    private var anchor = ProcessInfo.processInfo.systemUptime
    private var previewStart: TimeInterval?
    private var activeStyle: BreakApproach?
    private var cancellables = Set<AnyCancellable>()
    private let settings: AppSettings
    private let timer: TimerManager
    private let previewDuration: TimeInterval = 8

    init(settings: AppSettings = .shared, timer: TimerManager = .shared) {
        self.settings = settings
        self.timer = timer
        Publishers.CombineLatest4(timer.$state, timer.$timeRemaining,
                                  settings.$screenEdgeGlowEnabled, settings.$screenEdgeGlowLeadTime)
            .receive(on: RunLoop.main)
            .sink { [weak self] state, remaining, enabled, lead in
                guard let self else { return }
                let next = FlightReading.live(enabled: enabled, state: state, remaining: remaining, lead: lead)
                if next != live {
                    live = next
                    anchor = ProcessInfo.processInfo.systemUptime
                }
                if case .inBreak = state, isPreviewing { cancelPreview() }
                else { refresh() }
            }.store(in: &cancellables)
        settings.$breakApproach.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if isPreviewing { preview() } else { refresh() }
            }.store(in: &cancellables)
    }

    func preview() {
        guard !timer.isTakingBreak else { return }
        previewStart = ProcessInfo.processInfo.systemUptime
        isPreviewing = true
        refresh()
    }

    func cancelPreview() {
        previewStart = nil
        isPreviewing = false
        refresh()
    }

    private func refresh() {
        guard isPreviewing || live != nil else {
            animation?.invalidate()
            animation = nil
            clear()
            return
        }
        if activeStyle != settings.breakApproach {
            clear()
            activeStyle = settings.breakApproach
            if let live, !isPreviewing {
                NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                    userInfo: [.announcement: live.announcement, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
            }
        }
        if animation == nil {
            // The display clock exists only during a warning. Work time stays owned by TimerManager.
            let clock = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] clock in
                MainActor.assumeIsolated {
                    guard let self else { clock.invalidate(); return }
                    self.render()
                }
            }
            RunLoop.main.add(clock, forMode: .common)
            animation = clock
        }
        render()
    }

    private func clear() {
        if activeStyle == .menuBar { MenuBarManager.shared.showMenuFlight(nil) }
        activeStyle = nil
        stripHidden = false
        lastMenuFrame = nil
        strip?.orderOut(nil)
        badge?.orderOut(nil)
        strip = nil
        badge = nil
    }

    private func render() {
        guard let style = activeStyle else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let reading: FlightReading
        if let start = previewStart {
            let elapsed = now - start
            guard elapsed < previewDuration else { cancelPreview(); return }
            let lead = Double(settings.screenEdgeGlowLeadTime)
            reading = FlightReading(remaining: lead * (1 - elapsed / previewDuration), duration: lead)
        } else if let live {
            reading = reduced ? live : live.interpolated(by: now - anchor)
        } else { return }

        if style == .menuBar {
            let frame = reduced ? reading.seconds : Int(ceil(reading.remaining * 12))
            guard frame != lastMenuFrame else { return }
            lastMenuFrame = frame
            MenuBarManager.shared.showMenuFlight(reading)
            return
        }
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let bounds = screen.visibleFrame
        let panel = strip ?? FlightPanel(atDisplayEdge: style == .edge || style == .adaptive)
        strip = panel
        let frame: CGRect
        if style == .capsule {
            frame = CGRect(x: bounds.midX - Style.capsule.width / 2,
                           y: bounds.maxY - Style.capsule.height - IrisDesign.Space.small,
                           width: Style.capsule.width, height: Style.capsule.height)
        } else {
            frame = FlightReading.edgeFrame(display: screen.frame)
            let hidden = pointer.y - frame.minY < Style.fadeDistance
            if panel.isVisible && stripHidden != hidden {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = reduced ? 0 : Style.fadeTime
                    panel.animator().alphaValue = hidden ? 0 : 1
                }
            } else if !panel.isVisible {
                panel.alphaValue = hidden ? 0 : 1
            }
            stripHidden = hidden
        }
        panel.display(ApproachView(style: style, reading: reading, theme: settings.colorTheme), frame: frame)
        if style == .adaptive && reading.showsCursor {
            let tip = badge ?? FlightPanel()
            badge = tip
            let origin = FlightReading.cursorOrigin(pointer: pointer, size: Style.cursor, bounds: bounds)
            tip.display(ApproachView(style: style, reading: reading, theme: settings.colorTheme, cursor: true),
                        frame: CGRect(origin: origin, size: Style.cursor))
        } else if let badge {
            badge.orderOut(nil)
            self.badge = nil
        }
    }
}
