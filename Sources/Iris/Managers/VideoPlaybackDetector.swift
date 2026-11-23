import Foundation
import AppKit
import CoreAudio

public final class VideoPlaybackDetector: ObservableObject {
    public static let shared = VideoPlaybackDetector()

    @Published public private(set) var isVideoPlaying: Bool = false
    @Published public private(set) var activeVideoAppName: String?

    private var checkTimer: Timer?
    private var lastCheckTime: Date = .distantPast
    private var cachedIsPlaying: Bool = false

    private let videoBundleIdentifiers: Set<String> = [
        "com.colliderli.iina",
        "org.videolan.vlc",
        "com.apple.QuickTimePlayerX",
        "io.mpv",
        "com.apple.TV",
        "com.plexapp.plex",
        "com.infuse",
        "com.subliminal.Elmedia-Player"
    ]

    private let browserBundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.brave.Browser",
        "company.thebrowser.Browser",
        "org.mozilla.firefox",
        "com.microsoft.edgemac"
    ]

    private init() {
        startMonitoring()
    }

    public func startMonitoring() {
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.updateStatus()
        }
    }

    public func stopMonitoring() {
        checkTimer?.invalidate()
        checkTimer = nil
    }

    /// Checks whether any audio is currently streaming through the default macOS output device
    public static func isAudioOutputActive() -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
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

    /// Fast synchronous evaluation with 0.8s cache to avoid redundant CoreAudio / workspace queries during rapid ticks
    public func isVideoPlayingOnScreen() -> Bool {
        let now = Date()
        if now.timeIntervalSince(lastCheckTime) < 0.8 {
            return cachedIsPlaying
        }
        let result = evaluateVideoPlaying()
        cachedIsPlaying = result
        lastCheckTime = now
        DispatchQueue.main.async { [weak self] in
            self?.isVideoPlaying = result
        }
        return result
    }

    public func updateStatus() {
        let result = evaluateVideoPlaying()
        cachedIsPlaying = result
        lastCheckTime = Date()
        if isVideoPlaying != result {
            DispatchQueue.main.async { [weak self] in
                self?.isVideoPlaying = result
            }
        }
    }

    private func evaluateVideoPlaying() -> Bool {
        let runningApps = NSWorkspace.shared.runningApplications

        // 1. Check dedicated video players (IINA, VLC, QuickTime, mpv, Infuse, etc.)
        let activeVideoApp = runningApps.first { app in
            guard let id = app.bundleIdentifier else { return false }
            return videoBundleIdentifiers.contains(id) && !app.isTerminated
        }

        if let videoApp = activeVideoApp {
            let isOutputting = Self.isAudioOutputActive()
            let isFrontmost = (NSWorkspace.shared.frontmostApplication?.bundleIdentifier == videoApp.bundleIdentifier)
            if isOutputting || isFrontmost {
                activeVideoAppName = videoApp.localizedName
                return true
            }
        }

        // 2. Check MediaPlaybackManager / MediaRemote playback
        if MediaPlaybackManager.shared.isMediaPlaying {
            activeVideoAppName = MediaPlaybackManager.shared.lastKnownPlayingTitle.isEmpty ? "Media" : MediaPlaybackManager.shared.lastKnownPlayingTitle
            return true
        }

        // 3. Check web browsers with active audio output when frontmost or in full-screen
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           let id = frontmost.bundleIdentifier,
           browserBundleIdentifiers.contains(id) {
            if Self.isAudioOutputActive() {
                activeVideoAppName = frontmost.localizedName
                return true
            }
        }

        activeVideoAppName = nil
        return false
    }
}
