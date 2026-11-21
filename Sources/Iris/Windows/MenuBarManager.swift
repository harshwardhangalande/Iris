import AppKit
import SwiftUI
import Combine

public final class MenuBarManager: NSObject {
    public static let shared = MenuBarManager()

    private var statusItem: NSStatusItem!
    private var cancellables = Set<AnyCancellable>()
    private var settingsWindow: NSWindow?

    override private init() {
        super.init()
        setupStatusItem()
        observeTimer()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "eye.circle", accessibilityDescription: "Iris")
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(statusItemClicked)
        }
        updateMenu()
    }

    private func observeTimer() {
        TimerManager.shared.$timeRemaining
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)

        TimerManager.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenu()
                self?.updateStatusTitle()
            }
            .store(in: &cancellables)
    }

    private func updateStatusTitle() {
        guard let button = statusItem.button else { return }
        let timer = TimerManager.shared

        switch timer.state {
        case .working:
            let minutes = max(1, Int(ceil(timer.timeRemaining / 60.0)))
            button.title = " \(minutes)m"
            button.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Iris")
        case .inBreak:
            let seconds = Int(timer.timeRemaining)
            button.title = " \(seconds)s"
            button.image = NSImage(systemSymbolName: "eye.fill", accessibilityDescription: "Break Active")
        case .paused:
            button.title = " Paused"
            button.image = NSImage(systemSymbolName: "pause.circle", accessibilityDescription: "Paused")
        case .idle:
            button.title = " Idle"
            button.image = NSImage(systemSymbolName: "moon.fill", accessibilityDescription: "Idle")
        }
    }

    @objc private func statusItemClicked() {
        updateMenu()
        statusItem.button?.performClick(nil)
    }

    public func updateMenu() {
        let menu = NSMenu()
        let timer = TimerManager.shared
        let stats = StatsManager.shared

        // Status Header
        let statusTitle: String
        switch timer.state {
        case .working:
            let minutes = Int(timer.timeRemaining / 60.0)
            let seconds = Int(timer.timeRemaining) % 60
            statusTitle = "Next: \(timer.nextBreakType.title) in \(minutes)m \(seconds)s"
        case .inBreak(let type):
            statusTitle = "Break in progress (\(type.title))"
        case .paused(let reason):
            statusTitle = "Paused: \(reason ?? "Manual")"
        case .idle:
            statusTitle = "Away from computer (Idle)"
        }

        let headerItem = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)
        menu.addItem(NSMenuItem.separator())

        // Quick Actions
        let startNextItem = NSMenuItem(title: "Start Next Break (\(timer.nextBreakType.title))", action: #selector(startNextBreak), keyEquivalent: "b")
        startNextItem.target = self
        menu.addItem(startNextItem)

        let startLongItem = NSMenuItem(title: "Start Long Rest (5m)", action: #selector(startLongBreak), keyEquivalent: "l")
        startLongItem.target = self
        menu.addItem(startLongItem)

        menu.addItem(NSMenuItem.separator())

        // Snooze Submenu
        let snoozeMenu = NSMenu()
        let snooze5 = NSMenuItem(title: "Snooze 5 Minutes", action: #selector(snooze5Min), keyEquivalent: "")
        snooze5.target = self
        snoozeMenu.addItem(snooze5)

        let snooze15 = NSMenuItem(title: "Snooze 15 Minutes", action: #selector(snooze15Min), keyEquivalent: "")
        snooze15.target = self
        snoozeMenu.addItem(snooze15)

        let snoozeItem = NSMenuItem(title: "Snooze Upcoming Break", action: nil, keyEquivalent: "")
        snoozeItem.submenu = snoozeMenu
        menu.addItem(snoozeItem)

        // Pause / Resume
        if case .paused = timer.state {
            let resumeItem = NSMenuItem(title: "Resume Work Mode", action: #selector(resumeTimer), keyEquivalent: "r")
            resumeItem.target = self
            menu.addItem(resumeItem)
        } else {
            let pauseMenu = NSMenu()
            let pause30m = NSMenuItem(title: "Pause for 30 Minutes", action: #selector(pause30Min), keyEquivalent: "")
            pause30m.target = self
            pauseMenu.addItem(pause30m)

            let pause1h = NSMenuItem(title: "Pause for 1 Hour", action: #selector(pause1Hour), keyEquivalent: "")
            pause1h.target = self
            pauseMenu.addItem(pause1h)

            let pauseUntilTomorrow = NSMenuItem(title: "Pause for Today", action: #selector(pauseToday), keyEquivalent: "")
            pauseUntilTomorrow.target = self
            pauseMenu.addItem(pauseUntilTomorrow)

            let pauseItem = NSMenuItem(title: "Pause Iris", action: nil, keyEquivalent: "")
            pauseItem.submenu = pauseMenu
            menu.addItem(pauseItem)
        }

        menu.addItem(NSMenuItem.separator())

        // Daily Stats Summary
        let scoreTitle = "Today's Eye Score: \(stats.todayStats.eyeScore)% (\(stats.todayStats.breaksCompleted) breaks taken)"
        let scoreItem = NSMenuItem(title: scoreTitle, action: nil, keyEquivalent: "")
        scoreItem.isEnabled = false
        menu.addItem(scoreItem)

        menu.addItem(NSMenuItem.separator())

        // Preferences & Quit
        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit Iris", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Actions
    @objc private func startNextBreak() {
        TimerManager.shared.triggerBreak(type: TimerManager.shared.nextBreakType)
    }

    @objc private func startLongBreak() {
        TimerManager.shared.triggerBreak(type: .longBreak)
    }

    @objc private func snooze5Min() {
        TimerManager.shared.snoozeBreak(seconds: 300)
    }

    @objc private func snooze15Min() {
        TimerManager.shared.snoozeBreak(seconds: 900)
    }

    @objc private func pause30Min() {
        TimerManager.shared.pause(duration: 1800, reason: "Manual (30 min)")
    }

    @objc private func pause1Hour() {
        TimerManager.shared.pause(duration: 3600, reason: "Manual (1 hr)")
    }

    @objc private func pauseToday() {
        TimerManager.shared.pause(duration: 86400, reason: "Manual (Today)")
    }

    @objc private func resumeTimer() {
        TimerManager.shared.resume()
    }

    @objc public func openSettings() {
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
        window.center()
        window.isReleasedWhenClosed = false

        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
