import AppKit
import SwiftUI
import Combine

public final class MenuBarManager: NSObject {
    public static let shared = MenuBarManager()

    private var statusItem: NSStatusItem!
    var statusPanel: MenuBarStatusPanel?
    private var cancellables = Set<AnyCancellable>()
    private var settingsWindow: NSWindow?
    private var lastStatusTitle: String = ""
    private var lastStatusImageName: String = ""

    override private init() {
        super.init()
        setupStatusItem()
        setupStatusPanel()
        observeTimer()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "eye.circle", accessibilityDescription: "Iris")
            button.imagePosition = .imageLeading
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
    }

    private func updateStatusTitle() {
        guard let button = statusItem.button else { return }
        let timer = TimerManager.shared

        let newTitle: String
        let newImageName: String
        let accessibilityDesc: String

        if !timer.isWorkModeActive {
            newTitle = ""
            newImageName = "eye.circle"
            accessibilityDesc = "Iris (Stopped)"
        } else {
            switch timer.state {
            case .working:
                let minutes = max(1, Int(ceil(timer.timeRemaining / 60.0)))
                newTitle = " \(minutes)m"
                newImageName = "eye.fill"
                accessibilityDesc = "Iris (Active)"
            case .inBreak:
                let seconds = Int(timer.timeRemaining)
                newTitle = " \(seconds)s"
                newImageName = "leaf.circle.fill"
                accessibilityDesc = "Break Active"
            case .paused:
                newTitle = " Paused"
                newImageName = "pause.circle"
                accessibilityDesc = "Paused"
            case .idle:
                newTitle = " Idle"
                newImageName = "moon.fill"
                accessibilityDesc = "Idle"
            }
        }

        if button.title != newTitle {
            button.title = newTitle
        }
        if lastStatusImageName != newImageName {
            lastStatusImageName = newImageName
            button.image = NSImage(systemSymbolName: newImageName, accessibilityDescription: accessibilityDesc)
        }
    }

    @objc public func togglePanel() {
        guard let button = statusItem.button else { return }
        statusPanel?.toggle(relativeTo: button)
    }

    public func showPopover(tab: String? = nil) {
        if let tab = tab {
            PopoverViewModel.shared.selectedTab = tab
        }
        PopoverViewModel.shared.selectedDateOffset = 0
        guard let button = statusItem.button else { return }
        statusPanel?.show(relativeTo: button)
    }

    public func openSettingsTab(section: SettingsSidebarSection) {
        SettingsViewModel.shared.selectedSection = section
        openSettings()
    }

    // MARK: - Menu Actions (From Gear dropdown)
    @objc public func toggleWorkModeFromMenu() {
        TimerManager.shared.toggleWorkMode()
    }

    @objc public func resetTodayStatsFromMenu() {
        StatsManager.shared.resetTodayStats()
    }

    @objc public func resetAllStatsFromMenu() {
        let alert = NSAlert()
        alert.messageText = "Reset All Eye Health Scores & Stats?"
        alert.informativeText = "This will permanently clear all recorded history, monthly reports, and all-time statistics back to clean baseline."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Reset All")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            StatsManager.shared.resetAllStats()
        }
    }

    @objc public func toggleStartAtLogin() {
        LaunchAtLoginManager.shared.toggle()
    }

    @objc public func openRoadmap() {
        if let url = URL(string: "https://github.com/harshwardhangalande/Iris#roadmap") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openDocs() {
        if let url = URL(string: "https://github.com/harshwardhangalande/Iris#readme") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openDiscord() {
        if let url = URL(string: "https://github.com/harshwardhangalande/Iris/discussions") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openAbout() {
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc public func checkForUpdates() {
        let alert = NSAlert()
        alert.messageText = "Iris is up to date"
        alert.informativeText = "You are currently running version 2.0.0."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc public func openSettings() {
        statusPanel?.closePanel()

        if let win = settingsWindow {
            win.level = .floating
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView()
        let hostingController = NSHostingController(rootView: settingsView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Iris Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 760, height: 650))
        window.minSize = NSSize(width: 680, height: 540)
        window.center()
        window.level = .floating
        window.isReleasedWhenClosed = false

        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc public func quitApp() {
        NSApp.terminate(nil)
    }
}

// MARK: - Floating Liquid Status Panel
final class MenuBarStatusPanel: NSPanel {
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var lastDismissTime: Date = .distantPast
    private let viewModel: PopoverViewModel
    private let visualEffectView: NSVisualEffectView

    init(contentViewController: NSViewController, viewModel: PopoverViewModel) {
        self.viewModel = viewModel

        let effect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 384, height: 296))
        effect.material = .menu
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 14
        effect.layer?.masksToBounds = true
        effect.layer?.borderWidth = 0.5
        effect.layer?.borderColor = NSColor(white: 1.0, alpha: 0.14).cgColor
        self.visualEffectView = effect

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 384, height: 296),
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

        contentViewController.view.frame = effect.bounds
        contentViewController.view.autoresizingMask = [.width, .height]
        contentViewController.view.wantsLayer = true
        contentViewController.view.layer?.backgroundColor = NSColor.clear.cgColor
        contentViewController.view.layer?.isOpaque = false

        effect.addSubview(contentViewController.view)
        self.contentView = effect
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
            show(relativeTo: button)
        }
    }

    func show(relativeTo button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let buttonFrame = buttonWindow.convertToScreen(button.bounds)
        guard let screen = buttonWindow.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }

        let panelWidth: CGFloat = 384
        let panelHeight: CGFloat = 296

        var x = buttonFrame.midX - (panelWidth / 2)
        x = max(screen.visibleFrame.minX + 8, min(x, screen.visibleFrame.maxX - panelWidth - 8))
        let y = buttonFrame.minY - panelHeight - 6

        self.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
        self.alphaValue = 1.0
        self.orderFrontRegardless()
        self.makeKey()
        self.invalidateShadow()

        // Opens directly in place and slightly expands from top menu bar anchor with spring physics
        viewModel.selectedDateOffset = 0
        viewModel.triggerOpenAnimation()

        startMonitoring(for: button)
    }

    func closePanel() {
        guard isVisible else { return }
        lastDismissTime = Date()
        stopMonitoring()

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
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
