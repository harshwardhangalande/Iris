import AppKit
import SwiftUI
import Combine

public final class MenuBarManager: NSObject {
    public static let shared = MenuBarManager()

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var cancellables = Set<AnyCancellable>()
    private var settingsWindow: NSWindow?

    override private init() {
        super.init()
        setupStatusItem()
        setupPopover()
        observeTimer()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "eye.circle", accessibilityDescription: "Iris")
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover)
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 325)
        popover.behavior = .transient
        popover.animates = true

        let popoverView = MenuBarPopoverView()
        popover.contentViewController = NSHostingController(rootView: popoverView)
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

        if !timer.isWorkModeActive {
            button.title = ""
            button.image = NSImage(systemSymbolName: "eye.circle", accessibilityDescription: "Iris (Stopped)")
            return
        }

        switch timer.state {
        case .working:
            let minutes = max(1, Int(ceil(timer.timeRemaining / 60.0)))
            button.title = " \(minutes)m"
            button.image = NSImage(systemSymbolName: "eye.fill", accessibilityDescription: "Iris (Active)")
        case .inBreak:
            let seconds = Int(timer.timeRemaining)
            button.title = " \(seconds)s"
            button.image = NSImage(systemSymbolName: "leaf.circle.fill", accessibilityDescription: "Break Active")
        case .paused:
            button.title = " Paused"
            button.image = NSImage(systemSymbolName: "pause.circle", accessibilityDescription: "Paused")
        case .idle:
            button.title = " Idle"
            button.image = NSImage(systemSymbolName: "moon.fill", accessibilityDescription: "Idle")
        }
    }

    @objc public func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Menu Actions (From Gear dropdown)
    @objc public func toggleWorkModeFromMenu() {
        TimerManager.shared.toggleWorkMode()
    }

    @objc public func openRoadmap() {
        if let url = URL(string: "https://Iris.app/roadmap") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openDocs() {
        if let url = URL(string: "https://Iris.app/docs") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openDiscord() {
        if let url = URL(string: "https://discord.gg/Iris") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc public func openAbout() {
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc public func checkForUpdates() {
        let alert = NSAlert()
        alert.messageText = "Iris is up to date"
        alert.informativeText = "You are currently running version 1.0.0."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc public func openSettings() {
        popover.performClose(nil)

        if let win = settingsWindow {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView()
        let hostingController = NSHostingController(rootView: settingsView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Iris Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 760, height: 560))
        window.minSize = NSSize(width: 680, height: 500)
        window.center()
        window.isReleasedWhenClosed = false

        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc public func quitApp() {
        NSApp.terminate(nil)
    }
}
