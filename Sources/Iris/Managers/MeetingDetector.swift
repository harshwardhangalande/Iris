import Foundation
import AppKit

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
        "com.obsproject.obs-studio"
    ]

    private let screenShareBundleIdentifiers: Set<String> = [
        "com.apple.screencaptureui",
        "us.zoom.xos",
        "com.microsoft.teams",
        "com.microsoft.teams2",
        "com.cisco.webexmeetingsapp",
        "com.apple.FaceTime",
        "com.obsproject.obs-studio"
    ]

    // The work timer samples calls before advancing. Do not poll while stopped.
    private init() {}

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

    public static func isAudioInputActive() -> Bool {
        AudioHALHelper.isDefaultInputActive()
    }

    public func checkStatus() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.checkStatus()
            }
            return
        }

        let settings = AppSettings.shared
        var newActive = false
        var newReason: String? = nil

        if settings.pauseOnCameraMic && Self.isAudioInputActive() {
            newActive = true
            newReason = "Microphone / Call in progress"
        } else if settings.pauseOnScreenShare,
                  let frontmost = NSWorkspace.shared.frontmostApplication,
                  let bundleId = frontmost.bundleIdentifier,
                  screenShareBundleIdentifiers.contains(bundleId) {
            newActive = true
            newReason = "\(frontmost.localizedName ?? "Meeting / Share") is active"
        } else if settings.pauseOnCameraMic,
                  let frontmost = NSWorkspace.shared.frontmostApplication,
                  let bundleId = frontmost.bundleIdentifier,
                  videoCallBundleIdentifiers.contains(bundleId) {
            newActive = true
            newReason = "\(frontmost.localizedName ?? "Meeting app") is active"
        }

        if isMeetingOrRecordingActive != newActive {
            isMeetingOrRecordingActive = newActive
        }
        if activeReason != newReason {
            activeReason = newReason
        }
    }
}
