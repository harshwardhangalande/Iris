import Foundation
import AppKit
import CoreAudio

public final class MediaPlaybackManager: ObservableObject {
    public static let shared = MediaPlaybackManager()

    @Published public private(set) var wasMediaPausedByBreak: Bool = false
    @Published public private(set) var wasSystemMutedByIris: Bool = false
    @Published public private(set) var isMediaPlaying: Bool = false
    @Published public private(set) var lastKnownPlayingTitle: String = ""

    // Dynamic MediaRemote Function Definitions using Objective-C block bridging
    private typealias MRGetInfoBlock = @convention(block) (CFDictionary?) -> Void
    private typealias MRGetInfoFunc = @convention(c) (DispatchQueue, AnyObject) -> Void

    private typealias MRSetCanBeNowPlayingFunc = @convention(c) (Bool) -> Void
    private typealias MRSendCommand = @convention(c) (Int32, AnyObject?) -> Bool
    private typealias MRRegisterNotifs = @convention(c) (DispatchQueue) -> Void

    private var getInfoFn: MRGetInfoFunc?
    private var sendCommandFn: MRSendCommand?
    private var setCanBeNowPlayingFn: MRSetCanBeNowPlayingFunc?
    private var registerNotifsFn: MRRegisterNotifs?

    private var isBreakActive: Bool = false

    // MediaRemote Command Constants
    private enum MRCommand: Int32 {
        case play = 0
        case pause = 1
        case togglePlayPause = 2
        case stop = 3
    }

    private init() {
        loadMediaRemoteSymbols()
        setupNotificationObservers()
    }

    private func loadMediaRemoteSymbols() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) else {
            print("MediaPlaybackManager: MediaRemote.framework could not be opened.")
            return
        }

        if let sym = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
            getInfoFn = unsafeBitCast(sym, to: MRGetInfoFunc.self)
        }
        if let sym = dlsym(handle, "MRMediaRemoteSendCommand") {
            sendCommandFn = unsafeBitCast(sym, to: MRSendCommand.self)
        }
        if let sym = dlsym(handle, "MRMediaRemoteSetCanBeNowPlayingApplication") {
            setCanBeNowPlayingFn = unsafeBitCast(sym, to: MRSetCanBeNowPlayingFunc.self)
            setCanBeNowPlayingFn?(false)
        }
        if let sym = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") {
            registerNotifsFn = unsafeBitCast(sym, to: MRRegisterNotifs.self)
            registerNotifsFn?(DispatchQueue.main)
        }

        print("MediaPlaybackManager: MediaRemote initialized successfully.")
        fflush(stdout)
    }

    private func setupNotificationObservers() {
        // Observe Iris break lifecycle
        NotificationCenter.default.addObserver(
            forName: .irisBreakStarted,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.pauseMediaOnBreakStart()
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakEnded,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resumeMediaOnBreakEnd()
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakSkipped,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resumeMediaOnBreakEnd()
        }

        NotificationCenter.default.addObserver(
            forName: .irisBreakSnoozed,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resumeMediaOnBreakEnd()
        }

        // Clean-up on app quit: restore user's media and sound if Iris altered them
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            if self?.wasSystemMutedByIris == true {
                Self.setSystemMute(false)
            }
            if self?.wasMediaPausedByBreak == true {
                self?.resumeMediaOnBreakEnd()
            }
        }
    }

    // MARK: - CoreAudio System Mute Helpers

    public static func getSystemMute() -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dev: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let err = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        guard err == noErr, dev != kAudioDeviceUnknown else { return false }

        addr.mSelector = kAudioDevicePropertyMute
        addr.mScope = kAudioDevicePropertyScopeOutput
        var muted: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &muted)
        return muted != 0
    }

    public static func setSystemMute(_ muted: Bool) {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dev: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let err = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        guard err == noErr, dev != kAudioDeviceUnknown else { return }

        addr.mSelector = kAudioDevicePropertyMute
        addr.mScope = kAudioDevicePropertyScopeOutput
        var val: UInt32 = muted ? 1 : 0
        size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectSetPropertyData(dev, &addr, 0, nil, size, &val)
    }

    // MARK: - Query Playback Status

    public func checkIsPlaying(completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/swift")
            task.arguments = ["-e", """
            import Foundation
            let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW)
            typealias MRGetInfoBlock = @convention(block) (CFDictionary?) -> Void
            typealias MRGetInfoFunc = @convention(c) (DispatchQueue, AnyObject) -> Void
            let infoFn = unsafeBitCast(dlsym(handle, "MRMediaRemoteGetNowPlayingInfo"), to: MRGetInfoFunc.self)
            let sema = DispatchSemaphore(value: 0)
            infoFn(DispatchQueue.global(), ({ d in
                if let dict = d as? [String: Any], let rate = dict["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber {
                    print(rate.doubleValue)
                    if let title = dict["kMRMediaRemoteNowPlayingInfoTitle"] as? String {
                        print(title)
                    }
                } else {
                    print("-1")
                }
                sema.signal()
            } as MRGetInfoBlock) as AnyObject)
            _ = sema.wait(timeout: .now() + 1.2)
            exit(0)
            """]

            let pipe = Pipe()
            task.standardOutput = pipe
            do {
                try task.run()
                task.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let lines = output.components(separatedBy: .newlines)
                let rate = Double(lines.first ?? "") ?? -1.0
                let title = lines.count > 1 ? lines[1] : ""
                let isPlaying = rate > 0.0

                DispatchQueue.main.async {
                    self?.isMediaPlaying = isPlaying
                    if !title.isEmpty {
                        self?.lastKnownPlayingTitle = title
                    }
                    print("MediaPlaybackManager: checkIsPlaying result -> rate=\(rate), title='\(title)', isPlaying=\(isPlaying)")
                    fflush(stdout)
                    completion(isPlaying)
                }
            } catch {
                print("MediaPlaybackManager: checkIsPlaying process failed: \(error)")
                fflush(stdout)
                DispatchQueue.main.async {
                    completion(false)
                }
            }
        }
    }

    public func fetchNowPlayingInfo(completion: @escaping ([String: Any]?) -> Void) {
        if let fn = getInfoFn {
            let block: MRGetInfoBlock = { dict in
                completion(dict as? [String: Any])
            }
            fn(DispatchQueue.global(qos: .userInitiated), block as AnyObject)
        } else {
            completion(nil)
        }
    }

    // MARK: - Break Lifecycle Media Control

    public func pauseMediaOnBreakStart() {
        // Auto-mute audio if enabled and video/media is playing
        if AppSettings.shared.autoMuteAudioOnBreak {
            if VideoPlaybackDetector.shared.isVideoPlayingOnScreen() || isMediaPlaying {
                let alreadyMuted = Self.getSystemMute()
                if !alreadyMuted {
                    wasSystemMutedByIris = true
                    Self.setSystemMute(true)
                    print("MediaPlaybackManager: System sound auto-muted for break because video/media is playing.")
                }
            }
        }

        guard AppSettings.shared.pauseMediaOnBreak else {
            print("MediaPlaybackManager: Pause media on break is disabled in settings.")
            return
        }

        // Avoid re-triggering if break is already active
        if isBreakActive {
            return
        }
        isBreakActive = true
        wasMediaPausedByBreak = false

        // Check whether media is ACTUALLY actively playing right now before pausing
        checkIsPlaying { [weak self] isPlaying in
            guard let self = self else { return }

            // Guard against the break having already ended while the check was in flight
            guard self.isBreakActive else { return }

            if isPlaying {
                // Media was actively playing when break started! Pause it and mark that Iris paused it
                self.wasMediaPausedByBreak = true
                if let sendCmd = self.sendCommandFn {
                    _ = sendCmd(MRCommand.pause.rawValue, nil)
                }
                print("MediaPlaybackManager: Background media was actively playing. Paused by Iris for break.")
                fflush(stdout)
            } else {
                // Media was ALREADY paused (or nothing is playing)!
                // Do NOT send pause, and CRITICALLY do NOT set wasMediaPausedByBreak to true.
                self.wasMediaPausedByBreak = false
                print("MediaPlaybackManager: Background media is already paused or stopped. Will NOT auto-play on break end.")
                fflush(stdout)
            }
        }
    }

    public func resumeMediaOnBreakEnd() {
        // Restore system mute if it was muted by Iris for the break
        if wasSystemMutedByIris {
            Self.setSystemMute(false)
            wasSystemMutedByIris = false
            print("MediaPlaybackManager: Restored system sound output.")
        }

        guard isBreakActive else { return }
        isBreakActive = false

        guard AppSettings.shared.pauseMediaOnBreak else {
            wasMediaPausedByBreak = false
            return
        }

        guard wasMediaPausedByBreak else {
            print("MediaPlaybackManager: Media was not paused by Iris break (was already paused or stopped). Skipping resume.")
            return
        }

        wasMediaPausedByBreak = false

        // Direct explicit Play command via MediaRemote to restore playback
        if let sendCmd = self.sendCommandFn {
            _ = sendCmd(MRCommand.play.rawValue, nil)
            print("MediaPlaybackManager: Resumed background media playback ('\(lastKnownPlayingTitle)').")
        }
    }
}
