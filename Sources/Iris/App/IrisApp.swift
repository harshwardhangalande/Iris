import AppKit
import SwiftUI

public final class AppDelegate: NSObject, NSApplicationDelegate {
    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory app (menu bar only, no dock icon, LSUIElement = true)
        NSApp.setActivationPolicy(.accessory)

        // Initialize core services
        _ = MenuBarManager.shared
        _ = BreakOverlayController.shared
        _ = WellnessManager.shared
        _ = MeetingDetector.shared

        print("Iris initialized successfully in menu bar.")
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}

@main
struct IrisApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
