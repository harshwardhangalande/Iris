import Foundation
import AppKit

public final class VideoPlaybackDetector: ObservableObject {
    public static let shared = VideoPlaybackDetector()

    @Published public private(set) var isVideoPlaying: Bool = false
    @Published public private(set) var activeVideoAppName: String?

    private var checkTimer: Timer?
    private var lastCheckTime: Date = .distantPast
    private var cachedIsPlaying: Bool = false
    private let stateLock = NSLock()

    public static let videoBundleIdentifiers: Set<String> = [
        "com.colliderli.iina",
        "org.videolan.vlc",
        "com.apple.QuickTimePlayerX",
        "io.mpv",
        "com.apple.TV",
        "com.plexapp.plex",
        "com.infuse",
        "com.subliminal.Elmedia-Player"
    ]

    public static let browserBundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.brave.Browser",
        "company.thebrowser.Browser",
        "org.mozilla.firefox",
        "com.microsoft.edgemac",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "app.zen-browser.zen",
        "com.kagi.kagimacOS"
    ]

    private init() {}

    // Audio cues check on demand. Only the visible sound settings need live status.

    public func startMonitoring() {
        checkTimer?.invalidate()
        updateStatus()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.updateStatus()
        }
    }

    public func stopMonitoring() {
        checkTimer?.invalidate()
        checkTimer = nil
    }

    public static func isAudioOutputActive() -> Bool {
        AudioHALHelper.isDefaultOutputActive()
    }

    /// Thread-safe synchronous evaluation with 0.8s cache to avoid redundant CoreAudio / workspace queries.
    public func isVideoPlayingOnScreen() -> Bool {
        let now = Date()
        stateLock.lock()
        let isFresh = now.timeIntervalSince(lastCheckTime) < 0.8
        let cached = cachedIsPlaying
        stateLock.unlock()

        if isFresh {
            return cached
        }
        let (playing, appName) = evaluateVideoPlaying()
        stateLock.lock()
        cachedIsPlaying = playing
        lastCheckTime = now
        stateLock.unlock()

        DispatchQueue.main.async { [weak self] in
            self?.applyPublishedState(playing: playing, appName: appName)
        }
        return playing
    }

    public func updateStatus() {
        let (playing, appName) = evaluateVideoPlaying()
        stateLock.lock()
        cachedIsPlaying = playing
        lastCheckTime = Date()
        stateLock.unlock()

        if Thread.isMainThread {
            applyPublishedState(playing: playing, appName: appName)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.applyPublishedState(playing: playing, appName: appName)
            }
        }
    }

    private func applyPublishedState(playing: Bool, appName: String?) {
        if isVideoPlaying != playing {
            isVideoPlaying = playing
        }
        if activeVideoAppName != appName {
            activeVideoAppName = appName
        }
    }

    private func evaluateVideoPlaying() -> (Bool, String?) {
        let runningApps = NSWorkspace.shared.runningApplications
        let isOutputting = Self.isAudioOutputActive()
        let frontmost = NSWorkspace.shared.frontmostApplication
        let activeAudioApps = AudioHALHelper.activeAudioOutputApplications()

        // 1. Check dedicated video players (IINA, VLC, QuickTime, mpv, Infuse, etc.)
        if let videoApp = runningApps.first(where: {
            guard let id = $0.bundleIdentifier else { return false }
            return Self.videoBundleIdentifiers.contains(id) && !$0.isTerminated
        }) {
            let isFrontmost = (frontmost?.bundleIdentifier == videoApp.bundleIdentifier)
            let isPlayerOutputting = activeAudioApps.contains { $0.bundleIdentifier == videoApp.bundleIdentifier }
            if isPlayerOutputting || isOutputting || isFrontmost {
                return (true, videoApp.localizedName)
            }
        }

        #if !IRIS_SANDBOX
        // 2. Active MediaRemote playback only counts when audio is actually outputting
        if isOutputting && MediaPlaybackManager.shared.isMediaPlaying {
            let title = MediaPlaybackManager.shared.lastKnownPlayingTitle
            return (true, title.isEmpty ? "Media" : title)
        }

        #endif

        // 3. Per-process CoreAudio output check detects browser videos even on secondary displays or background PiP
        if let audioBrowser = activeAudioApps.first(where: { Self.browserBundleIdentifiers.contains($0.bundleIdentifier) }) {
            return (true, audioBrowser.localizedName)
        }

        // 4. Check web browsers with active audio output when frontmost (fallback for older macOS < 14.2)
        if let frontmost = frontmost,
           let id = frontmost.bundleIdentifier,
           Self.browserBundleIdentifiers.contains(id),
           isOutputting {
            return (true, frontmost.localizedName)
        }

        return (false, nil)
    }
}
