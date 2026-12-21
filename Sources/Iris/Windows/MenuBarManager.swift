import AppKit
import SwiftUI
import Combine

public final class MenuBarManager: NSObject, NSWindowDelegate {
    public static let shared = MenuBarManager()

    private enum StatusIconKind: Equatable {
        case appIcon
        case systemSymbol(String)
    }

    private var statusItem: NSStatusItem!
    var statusPanel: MenuBarStatusPanel?
    private var cancellables = Set<AnyCancellable>()
    private var settingsWindow: NSWindow?
    private var lastStatusIconKind: StatusIconKind?
    static let panelEmblem = buildMenuBarTemplateIcon(widthPt: 19, heightPt: 18)
    private lazy var menuBarAppIcon = Self.panelEmblem.copy() as! NSImage

    override private init() {
        super.init()
        setupStatusItem()
        setupStatusPanel()
        observeTimer()
        updateStatusTitle()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            applyStatusIcon(.appIcon, accessibilityDescription: "Iris", to: button)
            button.imagePosition = .imageOnly
            button.target = self
            button.action = #selector(togglePanel)
        }
    }

    private func setupStatusPanel() {
        let popoverView = MenuBarPopoverView(vm: PopoverViewModel.shared)
        let hostingController = NSHostingController(rootView: popoverView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = .clear

        statusPanel = MenuBarStatusPanel(contentViewController: hostingController, viewModel: PopoverViewModel.shared)
    }

    private func observeTimer() {
        TimerManager.shared.$timeRemaining
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)

        TimerManager.shared.$isWorkModeActive
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)

        TimerManager.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)

        AppSettings.shared.$showMenuBarTimer
            .combineLatest(AppSettings.shared.$screenEdgeGlowEnabled, AppSettings.shared.$screenEdgeGlowLeadTime)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)
    }

    private var showingFlight = false

    @MainActor
    func showMenuFlight(_ reading: FlightReading?) {
        guard let button = statusItem.button else { return }
        guard let reading else {
            if showingFlight {
                showingFlight = false
                lastStatusIconKind = nil
                button.setAccessibilityLabel(nil)
                updateStatusTitle()
            }
            return
        }
        showingFlight = true
        let size = IrisDesign.Approach.menu
        let workspace = NSWorkspace.shared
        let renderer = ImageRenderer(content: FlightTrail(style: .menuBar, reading: reading,
            reduced: workspace.accessibilityDisplayShouldReduceMotion,
            contrast: workspace.accessibilityDisplayShouldIncreaseContrast)
            .frame(width: size.width, height: size.height))
        renderer.scale = button.window?.backingScaleFactor ?? 2
        button.image = renderer.nsImage
        let title = AppSettings.shared.showMenuBarTimer ? " \(reading.seconds)s" : ""
        if button.title != title { button.title = title }
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        let label = "Iris, " + reading.announcement
        if button.toolTip != label {
            button.toolTip = label
            button.setAccessibilityLabel(label)
        }
    }

    private func updateStatusTitle() {
        guard !showingFlight else { return }
        guard let button = statusItem.button else { return }
        let timer = TimerManager.shared
        let showTimer = AppSettings.shared.showMenuBarTimer

        let rawTitle: String
        let newIconKind: StatusIconKind
        let accessibilityDesc: String

        if !timer.isWorkModeActive && !timer.isTakingBreak {
            rawTitle = ""
            newIconKind = .appIcon
            accessibilityDesc = "Iris (Stopped)"
        } else {
            switch timer.state {
            case .working:
                let minutes = max(1, Int(ceil(timer.timeRemaining / 60.0)))
                let settings = AppSettings.shared
                if let reading = FlightReading.live(enabled: settings.screenEdgeGlowEnabled, state: timer.state,
                                                    remaining: timer.timeRemaining, lead: settings.screenEdgeGlowLeadTime) {
                    rawTitle = " \(reading.seconds)s"
                    accessibilityDesc = "Iris, " + reading.announcement
                } else {
                    rawTitle = " \(minutes)m"
                    accessibilityDesc = "Iris (\(minutes)m until break)"
                }
                newIconKind = .appIcon
            case .inBreak:
                let seconds = Int(timer.timeRemaining)
                rawTitle = " \(seconds)s"
                newIconKind = .systemSymbol("leaf.circle.fill")
                accessibilityDesc = "Break Active (\(seconds)s)"
            case .paused:
                rawTitle = " Paused"
                newIconKind = .systemSymbol("pause.circle")
                accessibilityDesc = "Iris (Paused)"
            case .idle:
                rawTitle = " Idle"
                newIconKind = .systemSymbol("moon.fill")
                accessibilityDesc = "Iris (Idle)"
            }
        }

        let newTitle = showTimer ? rawTitle : ""

        if button.title != newTitle {
            button.title = newTitle
        }
        let targetImagePosition: NSControl.ImagePosition = newTitle.isEmpty ? .imageOnly : .imageLeading
        if button.imagePosition != targetImagePosition {
            button.imagePosition = targetImagePosition
        }
        if button.toolTip != accessibilityDesc {
            button.toolTip = accessibilityDesc
        }
        if lastStatusIconKind != newIconKind {
            applyStatusIcon(newIconKind, accessibilityDescription: accessibilityDesc, to: button)
        } else {
            button.image?.accessibilityDescription = accessibilityDesc
        }
    }

    private func applyStatusIcon(_ kind: StatusIconKind, accessibilityDescription: String, to button: NSStatusBarButton) {
        lastStatusIconKind = kind
        switch kind {
        case .appIcon:
            let icon = menuBarAppIcon
            icon.accessibilityDescription = accessibilityDescription
            button.image = icon
        case .systemSymbol(let symbolName):
            button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: accessibilityDescription)
        }
    }

    /// Renders the signature Iris emblem (upper arch, nested lower crescent, and horizon bar) as a crisp 1x/2x monochrome template glyph.
    private static func buildMenuBarTemplateIcon(widthPt: CGFloat, heightPt: CGFloat) -> NSImage {
        let result = NSImage(size: NSSize(width: widthPt, height: heightPt))
        result.isTemplate = true

        for scale in [1, 2] {
            let pxW = Int(ceil(widthPt)) * scale
            let pxH = Int(ceil(heightPt)) * scale
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pxW,
                pixelsHigh: pxH,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ) else { continue }

            rep.size = NSSize(width: widthPt, height: heightPt)
            NSGraphicsContext.saveGraphicsState()
            if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
                NSGraphicsContext.current = ctx
                let padX: CGFloat = 0.5
                let emblemW = widthPt - padX * 2
                let emblemH = emblemW * 0.72
                let drawRect = NSRect(x: padX, y: (heightPt - emblemH) / 2.0, width: emblemW, height: emblemH)
                drawIrisEmblem(in: drawRect)
            }
            NSGraphicsContext.restoreGraphicsState()
            result.addRepresentation(rep)
        }

        return result
    }

    private static func drawIrisEmblem(in rect: NSRect) {
        let w = rect.width
        let h = rect.height
        func pt(_ nx: CGFloat, _ nyTop: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + nx * w, y: rect.minY + (1.0 - nyTop) * h)
        }

        NSColor.black.setFill()

        // 1. Upper half-moon arch
        let upper = NSBezierPath()
        upper.move(to: pt(0.01, 0.70))
        upper.curve(to: pt(0.50, 0.01), controlPoint1: pt(0.03, 0.28), controlPoint2: pt(0.24, 0.01))
        upper.curve(to: pt(0.99, 0.70), controlPoint1: pt(0.76, 0.01), controlPoint2: pt(0.97, 0.28))
        upper.curve(to: pt(0.50, 0.27), controlPoint1: pt(0.84, 0.43), controlPoint2: pt(0.68, 0.27))
        upper.curve(to: pt(0.01, 0.70), controlPoint1: pt(0.32, 0.27), controlPoint2: pt(0.16, 0.43))
        upper.close()
        upper.fill()

        // 2. Inner lower half-moon crescent
        let lower = NSBezierPath()
        lower.move(to: pt(0.195, 0.43))
        lower.curve(to: pt(0.50, 0.95), controlPoint1: pt(0.165, 0.73), controlPoint2: pt(0.30, 0.95))
        lower.curve(to: pt(0.815, 0.55), controlPoint1: pt(0.67, 0.95), controlPoint2: pt(0.78, 0.77))
        lower.curve(to: pt(0.53, 0.78), controlPoint1: pt(0.74, 0.68), controlPoint2: pt(0.64, 0.78))
        lower.curve(to: pt(0.195, 0.43), controlPoint1: pt(0.36, 0.78), controlPoint2: pt(0.24, 0.63))
        lower.close()
        lower.fill()

        // 3. Horizon base bar
        let barYTop: CGFloat = 0.92
        let barHeight: CGFloat = 0.070
        let barRect = NSRect(
            x: rect.minX + 0.01 * w,
            y: rect.minY + (1.0 - (barYTop + barHeight)) * h,
            width: 0.98 * w,
            height: barHeight * h
        )
        let bar = NSBezierPath(roundedRect: barRect, xRadius: (barHeight * h) / 2.0, yRadius: (barHeight * h) / 2.0)
        bar.fill()
    }

    @objc public func togglePanel() {
        guard let button = statusItem.button else { return }
        statusPanel?.toggle(relativeTo: button)
    }

    public func showPopover(tab: String? = nil) {
        PopoverViewModel.shared.resetNavigation(tab: tab ?? "Now")
        guard let button = statusItem.button else { return }
        statusPanel?.show(relativeTo: button)
    }

    public func openSettingsTab(section: SettingsSidebarSection) {
        SettingsViewModel.shared.clearSearch()
        SettingsViewModel.shared.clearHighlight()
        SettingsViewModel.shared.pendingScrollRequest = nil
        if section == .screenBreaks {
            SettingsViewModel.shared.showCustomizeBreakScreen = false
        }
        SettingsViewModel.shared.selectedSection = section
        openSettings()
    }

    @MainActor
    public func openOnboarding() {
        statusPanel?.closePanel()
        OnboardingManager.shared.replayTour()
    }

    public func statusItemVisibility() -> MenuBarStatusVisibility {
        guard let button = statusItem.button,
              let buttonWindow = button.window else {
            return .hidden
        }
        let buttonFrame = buttonWindow.convertToScreen(button.bounds)
        let screen = buttonWindow.screen ?? NSScreen.main ?? NSScreen.screens.first
        let isVisible = buttonWindow.isVisible
        let isOccluded = !buttonWindow.occlusionState.contains(.visible)
        return Self.evaluateStatusItemVisibility(
            buttonFrame: buttonFrame,
            buttonWindowVisible: isVisible,
            buttonOccluded: isOccluded,
            screen: screen
        )
    }

    public static func evaluateStatusItemVisibility(
        buttonFrame: NSRect?,
        buttonWindowVisible: Bool,
        buttonOccluded: Bool,
        screen: NSScreen?
    ) -> MenuBarStatusVisibility {
        guard let frame = buttonFrame,
              let screen,
              buttonWindowVisible,
              !buttonOccluded,
              frame.width >= 4,
              frame.height >= 4 else {
            return .hidden
        }

        if screen.safeAreaInsets.top > 0,
           let rightArea = screen.auxiliaryTopRightArea {
            if frame.minX < rightArea.minX - 2.0 {
                return .behindNotchOrOverflow(screen: screen)
            }
        }

        if frame.minX < screen.frame.minX || frame.maxX > screen.frame.maxX {
            return .behindNotchOrOverflow(screen: screen)
        }

        return .visible(frame: frame, screen: screen)
    }

    @objc public func resetTodayStatsFromMenu() {
        if confirmReset(day: "today") { StatsManager.shared.resetTodayStats() }
    }

    @objc public func resetAllStatsFromMenu() {
        if confirmReset(day: nil) { StatsManager.shared.resetAllStats() }
    }

    func resetDay(_ date: String) {
        if confirmReset(day: date) { StatsManager.shared.resetSpecificDayScore(dateString: date) }
    }

    private func confirmReset(day: String?) -> Bool {
        statusPanel?.closePanel()
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = day.map { "Reset activity for \($0)?" } ?? "Reset all history?"
        alert.informativeText = day != nil ? "This removes this day’s activity and score. You can’t undo this." :
            "This permanently removes all activity, scores and streaks. You can’t undo this."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Reset").hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn
    }

    #if !IRIS_SANDBOX
    func openReleases() {
        NSWorkspace.shared.open(IrisSupportLinks.githubURL.appendingPathComponent("releases/latest"))
    }
    #endif

    @objc public func openDocs() {
        if let url = URL(string: "https://github.com/harshwardhangalande/Iris#readme") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openDiscussions() {
        if let url = URL(string: "https://github.com/harshwardhangalande/Iris/discussions") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openSettings() {
        statusPanel?.closePanel()

        if let win = settingsWindow {
            SettingsViewModel.shared.isWindowOpen = true
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView()
        let hostingController = NSHostingController(rootView: settingsView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Iris Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 760, height: 650))
        window.minSize = NSSize(width: 740, height: 520)
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self

        self.settingsWindow = window
        SettingsViewModel.shared.isWindowOpen = true
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func windowDidMiniaturize(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === settingsWindow {
            SettingsViewModel.shared.isWindowOpen = false
            VideoPlaybackDetector.shared.stopMonitoring()
        }
    }

    public func windowDidDeminiaturize(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === settingsWindow {
            SettingsViewModel.shared.isWindowOpen = true
        }
    }

    public func windowWillClose(_ notification: Notification) {
        if let closedWindow = notification.object as? NSWindow, closedWindow === settingsWindow {
            VideoPlaybackDetector.shared.stopMonitoring()
            SettingsViewModel.shared.isWindowOpen = false
            SettingsViewModel.shared.resetTransientSearchStateOnClose()
            settingsWindow = nil
        }
    }

    @objc public func quitApp() {
        NSApp.terminate(nil)
    }
}

// MARK: - Floating Liquid Status Panel
final class MenuBarStatusPanel: NSPanel {
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var closeGeneration: Int = 0
    private var lastDismissTime: Date = .distantPast
    private let viewModel: PopoverViewModel

    init(contentViewController: NSViewController, viewModel: PopoverViewModel) {
        self.viewModel = viewModel

        super.init(
            contentRect: NSRect(origin: .zero, size: PanelLayout.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.level = .popUpMenu
        self.isMovable = false
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.animationBehavior = .none

        self.contentViewController = contentViewController
        self.setContentSize(PanelLayout.size)
    }

    override var canBecomeKey: Bool {
        return true
    }

    override func cancelOperation(_ sender: Any?) {
        closePanel()
    }

    func toggle(relativeTo button: NSStatusBarButton) {
        if isVisible {
            closePanel()
        } else {
            if Date().timeIntervalSince(lastDismissTime) < 0.25 {
                return
            }
            viewModel.resetNavigation()
            show(relativeTo: button)
        }
    }

    func show(relativeTo button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let buttonFrame = buttonWindow.convertToScreen(button.bounds)
        guard let screen = buttonWindow.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }

        closeGeneration += 1
        let panelWidth = PanelLayout.size.width
        let panelHeight = PanelLayout.size.height

        var x = buttonFrame.midX - (panelWidth / 2)
        x = max(screen.visibleFrame.minX + 8, min(x, screen.visibleFrame.maxX - panelWidth - 8))
        let y = buttonFrame.minY - panelHeight - 6

        self.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
        self.alphaValue = 1.0
        self.orderFrontRegardless()
        self.makeKey()
        self.invalidateShadow()

        viewModel.selectedDateOffset = 0
        viewModel.isPanelOpen = true
        viewModel.triggerOpenAnimation()

        startMonitoring(for: button)
    }

    func closePanel() {
        guard isVisible else {
            viewModel.isPanelOpen = false
            return
        }
        closeGeneration += 1
        let gen = closeGeneration
        lastDismissTime = Date()
        stopMonitoring()

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self = self, self.closeGeneration == gen else { return }
            self.viewModel.isPanelOpen = false
            self.orderOut(nil)
        })
    }

    private func startMonitoring(for button: NSStatusBarButton) {
        stopMonitoring()

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            self?.closePanel()
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self else { return event }
            if event.window != self {
                self.closePanel()
            }
            return event
        }
    }

    private func stopMonitoring() {
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
    }
}
