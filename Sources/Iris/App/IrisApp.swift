import AppKit
import SwiftUI

@main
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory app (menu bar only, no dock icon, LSUIElement = true)
        NSApp.setActivationPolicy(.accessory)

        // Initialize core services
        _ = MenuBarManager.shared
        _ = BreakOverlayController.shared
        _ = WellnessManager.shared
        _ = MeetingDetector.shared
        _ = AutomationManager.shared
        _ = ScreenEdgeGlowController.shared
        _ = LockScreenWidgetController.shared

        // Automatically start counter when app starts at login or on launch (default 20 min Iris interval)
        if AppSettings.shared.autoStartOnLaunch || LaunchAtLoginManager.shared.isEnabled {
            TimerManager.shared.startWorkMode()
            print("Iris started automatically: 20-minute countdown active towards next Look Away break.")
        }

        // Distributed Notifications for CLI / Automated Testing with Rate-Limiting Protection
        var lastIPCActionTime = Date.distantPast
        let minimumIPCInterval: TimeInterval = 1.0

        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.triggerWater"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            WellnessManager.shared.triggerWaterReminder()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.triggerBlink"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            WellnessManager.shared.triggerBlinkReminder()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.triggerPosture"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            WellnessManager.shared.triggerPostureReminder()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.openSettings"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            MenuBarManager.shared.openSettings()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.openStats"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            MenuBarManager.shared.openSettingsTab(section: .stats)
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.openGeneral"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            MenuBarManager.shared.openSettingsTab(section: .general)
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.toggleLaunchAtLogin"), object: nil, queue: .main) { _ in
            LaunchAtLoginManager.shared.toggle()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.showPopover"), object: nil, queue: .main) { _ in
            MenuBarManager.shared.showPopover()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.showPopoverNow"), object: nil, queue: .main) { _ in
            MenuBarManager.shared.showPopover(tab: "Now")
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.showPopoverStats"), object: nil, queue: .main) { _ in
            MenuBarManager.shared.showPopover(tab: "Stats")
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.advanceSkip"), object: nil, queue: .main) { _ in
            TimerManager.shared.advanceSkipUpcomingBreak()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.triggerBreak"), object: nil, queue: .main) { _ in
            TimerManager.shared.triggerBreak(type: .shortBreak)
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.dismissBreak"), object: nil, queue: .main) { _ in
            BreakOverlayController.shared.dismissOverlay()
        }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.startWork"), object: nil, queue: .main) { _ in
            TimerManager.shared.startWorkMode()
        }

        print("Iris initialized successfully in menu bar. No windows shown on launch.")
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
