import Foundation
import ServiceManagement
import AppKit
import Combine

public final class LaunchAtLoginManager: ObservableObject {
    public static let shared = LaunchAtLoginManager()

    @Published public var isEnabled: Bool = false
    @Published public var statusMessage: String = ""

    private let defaults = UserDefaults.standard
    private let defaultsKey = "iris_start_at_login"

    private var launchAgentLabel: String {
        Bundle.main.bundleIdentifier ?? "com.harshwardhan.iris"
    }

    private var isIsolatedDevBundle: Bool {
        launchAgentLabel == "com.harshwardhan.iris.dev"
    }

    private var launchAgentURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private init() {
        self.isEnabled = checkIsEnabled()
    }

    public func checkIsEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            if status == .enabled {
                self.statusMessage = "Enabled via macOS System Service"
                return true
            }
        }

        // Check fallback LaunchAgent file
        if FileManager.default.fileExists(atPath: launchAgentURL.path) {
            self.statusMessage = "Enabled via login item"
            return true
        }

        self.statusMessage = ""
        return false
    }

    public func toggle() {
        setStartAtLogin(!isEnabled)
    }

    public func setStartAtLogin(_ enabled: Bool) {
        if isIsolatedDevBundle {
            self.isEnabled = false
            self.statusMessage = "Disabled in Iris Dev"
            return
        }
        if enabled {
            var smSuccess = false
            if #available(macOS 13.0, *) {
                do {
                    if SMAppService.mainApp.status == .enabled {
                        smSuccess = true
                    } else {
                        try SMAppService.mainApp.register()
                        smSuccess = (SMAppService.mainApp.status == .enabled)
                    }
                } catch {
                    print("SMAppService register error: \(error.localizedDescription)")
                }
            }

            if smSuccess {
                self.isEnabled = true
                self.statusMessage = "Enabled via macOS System Service"
                defaults.set(true, forKey: defaultsKey)
                removeLaunchAgentFallback()
            } else {
                installLaunchAgentFallback()
                self.isEnabled = true
                self.statusMessage = "Enabled via login item"
                defaults.set(true, forKey: defaultsKey)
            }
        } else {
            if #available(macOS 13.0, *) {
                if SMAppService.mainApp.status == .enabled {
                    try? SMAppService.mainApp.unregister()
                }
            }
            removeLaunchAgentFallback()
            self.isEnabled = false
            self.statusMessage = ""
            defaults.set(false, forKey: defaultsKey)
        }
    }

    private func installLaunchAgentFallback() {
        let appBundlePath = Bundle.main.bundlePath
        // Refuse persisting temporary DMG mount or App Translocation paths
        guard !appBundlePath.hasPrefix("/Volumes/"), !appBundlePath.contains("AppTranslocation") else {
            return
        }
        let executablePath = Bundle.main.executablePath ?? "\(appBundlePath)/Contents/MacOS/Iris"

        let plistContent: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": [executablePath],
            "ProcessType": "Interactive",
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        let launchAgentsDir = launchAgentURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: launchAgentsDir, withIntermediateDirectories: true)

        if let data = try? PropertyListSerialization.data(fromPropertyList: plistContent, format: .xml, options: 0) {
            try? data.write(to: launchAgentURL, options: .atomic)

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            process.arguments = ["bootstrap", "gui/\(getuid())", launchAgentURL.path]
            try? process.run()
            process.waitUntilExit()
        }
    }

    private func removeLaunchAgentFallback() {
        if FileManager.default.fileExists(atPath: launchAgentURL.path) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            process.arguments = ["bootout", "gui/\(getuid())", launchAgentURL.path]
            try? process.run()
            process.waitUntilExit()
            try? FileManager.default.removeItem(at: launchAgentURL)
        }
    }
}
