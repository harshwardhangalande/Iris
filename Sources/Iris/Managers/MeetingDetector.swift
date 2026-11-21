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
        "com.obsproject.obs-studio"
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

    /// Queries CoreAudio HAL to check whether microphone/audio input is actively streaming anywhere on macOS
    public static func isAudioInputActive() -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dev: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let err = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        guard err == noErr, dev != kAudioDeviceUnknown else { return false }

        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        let err2 = AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running)
        return err2 == noErr && running != 0
    }

    public func checkStatus() {
        // 1. Check if microphone input is actively streaming (Zoom, Meet, Teams, FaceTime, Slack Huddles, Discord)
        if Self.isAudioInputActive() {
            isMeetingOrRecordingActive = true
            activeReason = "Microphone / Call in progress"
            return
        }

        // 2. Check if a dedicated video conferencing application is frontmost
        let frontmostApp = NSWorkspace.shared.frontmostApplication
        if let frontmost = frontmostApp,
           let bundleId = frontmost.bundleIdentifier,
           videoCallBundleIdentifiers.contains(bundleId) {
            isMeetingOrRecordingActive = true
            activeReason = "\(frontmost.localizedName ?? "Meeting app") is active"
            return
        }

        isMeetingOrRecordingActive = false
        activeReason = nil
    }
}
