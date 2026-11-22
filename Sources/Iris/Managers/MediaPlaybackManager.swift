import Foundation
import AppKit

public final class MediaPlaybackManager: ObservableObject {
    public static let shared = MediaPlaybackManager()

    @Published public private(set) var wasMediaPausedByBreak: Bool = false
    @Published public private(set) var isMediaPlaying: Bool = false
    @Published public private(set) var lastKnownPlayingTitle: String = ""

    // Dynamic MediaRemote Function Definitions using Objective-C block bridging
    private typealias MRGetInfoBlock = @convention(block) (CFDictionary?) -> Void
    private typealias MRGetInfoFunc = @convention(c) (DispatchQueue, AnyObject) -> Void

    private typealias MRGetIsPlayingBlock = @convention(block) (Bool) -> Void
    private typealias MRGetIsPlayingFunc = @convention(c) (DispatchQueue, AnyObject) -> Void

    private typealias MRSendCommand = @convention(c) (Int32, AnyObject?) -> Bool
    private typealias MRRegisterNotifs = @convention(c) (DispatchQueue) -> Void

    private var getInfoFn: MRGetInfoFunc?
    private var sendCommandFn: MRSendCommand?
    private var getPlayingFn: MRGetIsPlayingFunc?
    private var registerNotifsFn: MRRegisterNotifs?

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
        if let sym = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") {
            getPlayingFn = unsafeBitCast(sym, to: MRGetIsPlayingFunc.self)
        }
        if let sym = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") {
            registerNotifsFn = unsafeBitCast(sym, to: MRRegisterNotifs.self)
            registerNotifsFn?(DispatchQueue.main)
        }

        print("MediaPlaybackManager: MediaRemote initialized successfully.")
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

        // Clean-up on app quit: restore user's media if Iris paused it
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            if self?.wasMediaPausedByBreak == true {
                self?.resumeMediaOnBreakEnd()
            }
        }
    }

    // MARK: - Query Playback Status

    public func checkIsPlaying(completion: @escaping (Bool) -> Void) {
        if let fn = getInfoFn {
            let block: MRGetInfoBlock = { [weak self] dict in
                if let d = dict as? [String: Any] {
                    if let title = d["kMRMediaRemoteNowPlayingInfoTitle"] as? String {
                        self?.lastKnownPlayingTitle = title
                    }
                    if let rate = d["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber {
                        let playing = rate.doubleValue > 0
                        self?.isMediaPlaying = playing
                        completion(playing)
                        return
                    }
                }
                // Fallback to getPlayingFn if dict has no rate
                if let isPlayingFn = self?.getPlayingFn {
                    let playingBlock: MRGetIsPlayingBlock = { playing in
                        self?.isMediaPlaying = playing
                        completion(playing)
                    }
                    isPlayingFn(DispatchQueue.main, playingBlock as AnyObject)
                } else {
                    completion(false)
                }
            }
            fn(DispatchQueue.main, block as AnyObject)
        } else if let isPlayingFn = getPlayingFn {
            let block: MRGetIsPlayingBlock = { [weak self] playing in
                self?.isMediaPlaying = playing
                completion(playing)
            }
            isPlayingFn(DispatchQueue.main, block as AnyObject)
        } else {
            completion(false)
        }
    }

    public func fetchNowPlayingInfo(completion: @escaping ([String: Any]?) -> Void) {
        if let fn = getInfoFn {
            let block: MRGetInfoBlock = { dict in
                completion(dict as? [String: Any])
            }
            fn(DispatchQueue.main, block as AnyObject)
        } else {
            completion(nil)
        }
    }

    // MARK: - Break Lifecycle Media Control

    public func pauseMediaOnBreakStart() {
        guard AppSettings.shared.pauseMediaOnBreak else {
            print("MediaPlaybackManager: Pause media on break is disabled in settings.")
            return
        }

        // Direct explicit Pause command via MediaRemote
        if let sendCmd = self.sendCommandFn {
            _ = sendCmd(MRCommand.pause.rawValue, nil)
            self.wasMediaPausedByBreak = true
            print("MediaPlaybackManager: Paused background media on break start.")
        } else {
            self.postMediaKeyEvent()
            self.wasMediaPausedByBreak = true
        }

        // Retrieve video / media title for logging/UI display
        self.fetchNowPlayingInfo { [weak self] info in
            if let title = info?["kMRMediaRemoteNowPlayingInfoTitle"] as? String {
                self?.lastKnownPlayingTitle = title
            }
        }
    }

    public func resumeMediaOnBreakEnd() {
        guard AppSettings.shared.pauseMediaOnBreak else {
            return
        }

        guard wasMediaPausedByBreak else {
            return
        }

        wasMediaPausedByBreak = false

        // Direct explicit Play command via MediaRemote
        if let sendCmd = self.sendCommandFn {
            _ = sendCmd(MRCommand.play.rawValue, nil)
            print("MediaPlaybackManager: Resumed background media playback.")
        } else {
            self.postMediaKeyEvent()
        }
    }

    // MARK: - Low-Level Media Key Simulation

    private func postMediaKeyEvent() {
        let NX_KEYTYPE_PLAY: Int32 = 16
        for state in [true, false] {
            let flags: NSEvent.ModifierFlags = state ? NSEvent.ModifierFlags(rawValue: 0xa00) : NSEvent.ModifierFlags(rawValue: 0xb00)
            let data1 = Int((NX_KEYTYPE_PLAY << 16) | (state ? 0xa00 : 0xb00))
            if let ev = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ), let cg = ev.cgEvent {
                cg.post(tap: .cgSessionEventTap)
            }
        }
    }
}
