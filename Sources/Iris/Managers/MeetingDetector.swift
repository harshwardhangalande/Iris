import Foundation
import AppKit
import CoreAudio

public final class MeetingDetector: ObservableObject {
    public static let shared = MeetingDetector()

    @Published public private(set) var isMeetingOrRecordingActive: Bool = false
    @Published public private(set) var activeReason: String?

    private var checkTimer: Timer?

    private let videoCallBundleIdentifiers: Set<String> = [
        "us.zoom.xos",
        "com.microsoft.teams",
        "com.microsoft.teams2",
        "com.cisco.webexmeetingsapp",
        "com.apple.FaceTime",
        "com.tinyspeck.slackmacgap",
        "com.obsproject.obs-studio",
        "com.apple.QuickTimePlayerX"
    ]

    private init() {
        startMonitoring()
    }

    public func startMonitoring() {
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.checkStatus()
        }
    }

    public func stopMonitoring() {
        checkTimer?.invalidate()
        checkTimer = nil
    }

    public func checkStatus() {
        // Check if any video conferencing or screen capture app is active
        let runningApps = NSWorkspace.shared.runningApplications
        for app in runningApps {
            if let bundleId = app.bundleIdentifier, videoCallBundleIdentifiers.contains(bundleId) {
                // If it's active or frontmost
                if app.isActive {
                    isMeetingOrRecordingActive = true
                    activeReason = "\(app.localizedName ?? "Meeting app") is active"
                    return
                }
            }
        }

        isMeetingOrRecordingActive = false
        activeReason = nil
    }
}
