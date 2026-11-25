import Foundation
import AppKit
import CoreAudio

public final class MediaPlaybackManager: ObservableObject {
    public static let shared = MediaPlaybackManager()

    @Published public private(set) var wasMediaPausedByBreak: Bool = false
    @Published public private(set) var wasSystemMutedByIris: Bool = false
    @Published public private(set) var isMediaPlaying: Bool = false
    @Published public private(set) var lastKnownPlayingTitle: String = ""

    private let didAutoMuteKey = "iris_did_auto_mute_system"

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
        restoreAutoMuteAfterUncleanExitIfNeeded()
        setupNotificationObservers()
    }

    private func restoreAutoMuteAfterUncleanExitIfNeeded() {
        let d = UserDefaults.standard
        if d.bool(forKey: didAutoMuteKey) {
            d.set(false, forKey: didAutoMuteKey)
            if Self.getSystemMute() {
                Self.setSystemMute(false)
            }
        }
    }

    private func loadMediaRemoteSymbols() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) else {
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
    }

    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            if self.wasSystemMutedByIris {
                Self.setSystemMute(false)
                UserDefaults.standard.set(false, forKey: self.didAutoMuteKey)
                self.wasSystemMutedByIris = false
            }
            if self.wasMediaPausedByBreak {
                self.resumeMediaOnBreakEnd()
            }
        }
    }

    // MARK: - CoreAudio System Mute Helpers

    public static func getSystemMute() -> Bool {
        AudioHALHelper.getSystemOutputMute()
    }

    public static func setSystemMute(_ muted: Bool) {
        AudioHALHelper.setSystemOutputMute(muted)
    }

    // MARK: - Query Playback Status (In-Process MediaRemote, Zero Subprocess Spawning)

    public func checkIsPlaying(completion: @escaping (Bool) -> Void) {
        guard let fn = getInfoFn else {
            DispatchQueue.main.async { [weak self] in
                self?.isMediaPlaying = false
                completion(false)
            }
            return
        }

        let lock = NSLock()
        var finished = false
        let finishOnce: (Bool, String) -> Void = { [weak self] playing, title in
            lock.lock()
            let shouldComplete = !finished
            finished = true
            lock.unlock()
            guard shouldComplete else { return }

            DispatchQueue.main.async {
                self?.isMediaPlaying = playing
                if !title.isEmpty {
                    self?.lastKnownPlayingTitle = title
                }
                completion(playing)
            }
        }

        let block: MRGetInfoBlock = { dict in
            if let info = dict as? [String: Any],
               let rate = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber {
                let title = (info["kMRMediaRemoteNowPlayingInfoTitle"] as? String) ?? ""
                finishOnce(rate.doubleValue > 0.0, title)
            } else {
                finishOnce(false, "")
            }
        }

        fn(DispatchQueue.global(qos: .userInitiated), block as AnyObject)

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.8) {
            finishOnce(false, "")
        }
    }

    public func fetchNowPlayingInfo(completion: @escaping ([String: Any]?) -> Void) {
        guard let fn = getInfoFn else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        let block: MRGetInfoBlock = { dict in
            let parsed = dict as? [String: Any]
            DispatchQueue.main.async { completion(parsed) }
        }
        fn(DispatchQueue.global(qos: .userInitiated), block as AnyObject)
    }

    // MARK: - Break Lifecycle Media Control

    public func pauseMediaOnBreakStart() {
        // Auto-mute system output if enabled and video/audio output is actively playing
        if AppSettings.shared.autoMuteAudioOnBreak {
            if VideoPlaybackDetector.shared.isVideoPlayingOnScreen() || AudioHALHelper.isDefaultOutputActive() {
                if !Self.getSystemMute() {
                    wasSystemMutedByIris = true
                    UserDefaults.standard.set(true, forKey: didAutoMuteKey)
                    Self.setSystemMute(true)
                }
            }
        }

        guard AppSettings.shared.pauseMediaOnBreak else { return }
        if isBreakActive { return }
        isBreakActive = true
        wasMediaPausedByBreak = false

        checkIsPlaying { [weak self] isPlaying in
            guard let self = self, self.isBreakActive else { return }
            if isPlaying {
                self.wasMediaPausedByBreak = true
                _ = self.sendCommandFn?(MRCommand.pause.rawValue, nil)
            } else {
                self.wasMediaPausedByBreak = false
            }
        }
    }

    public func resumeMediaOnBreakEnd() {
        isMediaPlaying = false

        if wasSystemMutedByIris {
            Self.setSystemMute(false)
            wasSystemMutedByIris = false
            UserDefaults.standard.set(false, forKey: didAutoMuteKey)
        }

        guard isBreakActive else { return }
        isBreakActive = false

        guard AppSettings.shared.pauseMediaOnBreak, wasMediaPausedByBreak else {
            wasMediaPausedByBreak = false
            return
        }

        wasMediaPausedByBreak = false
        _ = sendCommandFn?(MRCommand.play.rawValue, nil)
    }
}
