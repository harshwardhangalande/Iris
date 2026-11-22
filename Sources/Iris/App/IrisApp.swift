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

        // Distributed Notifications for CLI / Automated Testing with Rate-Limiting Protection
        var lastIPCActionTime = Date.distantPast
        let minimumIPCInterval: TimeInterval = 1.0

        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.iris.triggerWater"), object: nil, queue: .main) { _ in
            let now = Date()
            guard now.timeIntervalSince(lastIPCActionTime) >= minimumIPCInterval else { return }
            lastIPCActionTime = now
            WellnessManager.shared.triggerWaterReminder()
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

        print("Iris initialized successfully in menu bar. No windows shown on launch.")
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
