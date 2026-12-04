import Foundation
import AppKit
import CoreAudio
import ApplicationServices
import ObjectiveC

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
    private typealias MRGetClientsFunc = @convention(c) (DispatchQueue, AnyObject) -> Void
    private typealias MRGetClientFunc = @convention(c) (DispatchQueue, AnyObject) -> Void

    private typealias MRSetCanBeNowPlayingFunc = @convention(c) (Bool) -> Void
    private typealias MRSendCommand = @convention(c) (Int32, AnyObject?) -> Bool
    private typealias MRRegisterNotifs = @convention(c) (DispatchQueue) -> Void

    private var getInfoFn: MRGetInfoFunc?
    private var getClientsFn: MRGetClientsFunc?
    private var getClientFn: MRGetClientFunc?
    private var sendCommandFn: MRSendCommand?
    private var setCanBeNowPlayingFn: MRSetCanBeNowPlayingFunc?
    private var registerNotifsFn: MRRegisterNotifs?

    private var isBreakActive: Bool = false
    private var breakSessionToken: UInt64 = 0

    // Track ONLY the exact players we actually paused so background paused apps (like IINA) are never unpaused.
    private var pausedGlobalActiveClient: Bool = false
    private var pausedPlayerPaths: [(bundleIdentifier: String, playerPath: AnyObject)] = []
    private var pausedByAXSpacePIDs: [pid_t] = []
    private var pausedByAXButtonPIDs: [pid_t] = []

    // MediaRemote Command Constants
    private enum MRCommand: Int32 {
        case play = 0
        case pause = 1
        case togglePlayPause = 2
        case stop = 3
    }

    // MRPlaybackState values returned by MRNowPlayingRequest
    private enum MRPlaybackStateValue: UInt32 {
        case unknown = 0
        case playing = 1
        case paused = 2
        case stopped = 3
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
        if let sym = dlsym(handle, "MRMediaRemoteGetNowPlayingClients") {
            getClientsFn = unsafeBitCast(sym, to: MRGetClientsFunc.self)
        }
        if let sym = dlsym(handle, "MRMediaRemoteGetNowPlayingClient") {
            getClientFn = unsafeBitCast(sym, to: MRGetClientFunc.self)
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

    // MARK: - Pure Parsing Helper (Testable)

    /// Evaluates MediaRemote metadata + optional MRPlaybackState. HLS/embed streams often omit PlaybackRate while playbackState == 1 (Playing).
    public static func parsePlaybackInfo(_ info: [String: Any]?, fallbackPlaybackState: UInt32? = nil) -> (isPlaying: Bool, title: String) {
        let title = (info?["kMRMediaRemoteNowPlayingInfoTitle"] as? String) ?? ""
        if let rate = info?["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber {
            if rate.doubleValue > 0.0 {
                return (true, title)
            }
            if fallbackPlaybackState == MRPlaybackStateValue.playing.rawValue {
                return (true, title)
            }
            return (false, title)
        }
        if fallbackPlaybackState == MRPlaybackStateValue.playing.rawValue {
            return (true, title)
        }
        return (false, title)
    }

    // MARK: - Query Playback Status (Multi-Client MediaRemote + CoreAudio Process Detection)

    public func checkIsPlaying(completion: @escaping (Bool) -> Void) {
        let activeAudioApps = AudioHALHelper.activeAudioOutputApplications()

        probeAllClients(activeAudioApps: activeAudioApps) { [weak self] globalPlaying, activeClients, globalTitle in
            let isPlayingNow = globalPlaying || !activeClients.isEmpty || !activeAudioApps.isEmpty
            let resolvedTitle = !globalTitle.isEmpty
                ? globalTitle
                : (activeClients.first?.title.isEmpty == false ? activeClients.first?.title ?? "" : (activeAudioApps.first?.localizedName ?? ""))

            DispatchQueue.main.async {
                self?.isMediaPlaying = isPlayingNow
                if !resolvedTitle.isEmpty {
                    self?.lastKnownPlayingTitle = resolvedTitle
                }
                completion(isPlayingNow)
            }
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
        let pauseEnabled = AppSettings.shared.pauseMediaOnBreak
        let autoMuteEnabled = AppSettings.shared.autoMuteAudioOnBreak

        guard pauseEnabled || autoMuteEnabled else { return }

        if isBreakActive { return }
        breakSessionToken &+= 1
        let sessionToken = breakSessionToken
        isBreakActive = true
        wasMediaPausedByBreak = false
        pausedGlobalActiveClient = false
        pausedPlayerPaths.removeAll()
        pausedByAXSpacePIDs.removeAll()
        pausedByAXButtonPIDs.removeAll()

        // If user ONLY wants audio muting and NOT pausing media, apply mute immediately.
        if !pauseEnabled {
            if autoMuteEnabled, (VideoPlaybackDetector.shared.isVideoPlayingOnScreen() || AudioHALHelper.isDefaultOutputActive()) {
                applySystemMuteForBreak()
            }
            return
        }

        // Snapshot live CoreAudio output processes BEFORE any mute call so Chromium/iframe output is visible.
        let preAudioApps = AudioHALHelper.activeAudioOutputApplications()

        probeAllClients(activeAudioApps: preAudioApps) { [weak self] globalPlaying, playingClients, _ in
            guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken else { return }

            var targetedBundleIDs = Set<String>()
            for client in playingClients {
                self.wasMediaPausedByBreak = true
                if !self.pausedPlayerPaths.contains(where: { $0.bundleIdentifier == client.bundleIdentifier }) {
                    self.pausedPlayerPaths.append((client.bundleIdentifier, client.resolvedPlayerPath))
                }
                targetedBundleIDs.insert(client.bundleIdentifier)
                self.sendCommand(UInt32(MRCommand.pause.rawValue), to: client.resolvedPlayerPath)
            }

            // Pause global NowPlaying only if it is playing or active audio exists; only resume it if global was actually playing.
            if globalPlaying {
                self.pausedGlobalActiveClient = true
                self.wasMediaPausedByBreak = true
                _ = self.sendCommandFn?(MRCommand.pause.rawValue, nil)
            } else if !preAudioApps.isEmpty {
                // MRCommand.pause (1) is strictly Pause (never Play), so it will not unpause background apps like IINA.
                _ = self.sendCommandFn?(MRCommand.pause.rawValue, nil)
            }

            // Also dispatch MRCommand.pause directly to any browser/media app outputting audio even if masked by another paused client.
            for audioApp in preAudioApps where !targetedBundleIDs.contains(audioApp.bundleIdentifier) {
                self.resolvePlayerPath(bundleIdentifier: audioApp.bundleIdentifier, pid: audioApp.pid) { [weak self] resolvedPath in
                    DispatchQueue.main.async {
                        guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken,
                              let resolvedPath = resolvedPath,
                              self.resolvedBundleIdentifier(of: resolvedPath) == audioApp.bundleIdentifier else { return }
                        self.sendCommand(UInt32(MRCommand.pause.rawValue), to: resolvedPath)
                    }
                }
            }

            // Closed-loop verification: wait briefly for MediaRemote pauses to take effect BEFORE muting CoreAudio.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
                guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken else { return }

                let remainingAudioApps = AudioHALHelper.activeAudioOutputApplications()
                let remainingPIDs = Set(remainingAudioApps.map { $0.pid })

                // Any app outputting audio at t=0 that became silent at t=0.20s was paused via MediaRemote.
                for preApp in preAudioApps where !remainingPIDs.contains(preApp.pid) {
                    self.wasMediaPausedByBreak = true
                    if !self.pausedPlayerPaths.contains(where: { $0.bundleIdentifier == preApp.bundleIdentifier }) {
                        self.resolvePlayerPath(bundleIdentifier: preApp.bundleIdentifier, pid: preApp.pid) { [weak self] resolved in
                            DispatchQueue.main.async {
                                guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken,
                                      let resolved = resolved,
                                      self.resolvedBundleIdentifier(of: resolved) == preApp.bundleIdentifier else { return }
                                if !self.pausedPlayerPaths.contains(where: { $0.bundleIdentifier == preApp.bundleIdentifier }) {
                                    self.pausedPlayerPaths.append((preApp.bundleIdentifier, resolved))
                                }
                            }
                        }
                    }
                }

                // Fallback for embedded browser videos (e.g. cross-origin iframes like Anikoto) that kept playing.
                let stillPlayingBrowsers = remainingAudioApps.filter {
                    VideoPlaybackDetector.browserBundleIdentifiers.contains($0.bundleIdentifier)
                }

                if !stillPlayingBrowsers.isEmpty && AXIsProcessTrusted() {
                    var attemptedAX = false
                    for browser in stillPlayingBrowsers {
                        if self.pauseBrowserViaAccessibility(app: browser, sessionToken: sessionToken) {
                            attemptedAX = true
                        }
                    }
                    let muteDelay: TimeInterval = attemptedAX ? 0.16 : 0.0
                    DispatchQueue.main.asyncAfter(deadline: .now() + muteDelay) { [weak self] in
                        guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken else { return }
                        if autoMuteEnabled,
                           (VideoPlaybackDetector.shared.isVideoPlayingOnScreen() || AudioHALHelper.isDefaultOutputActive()) {
                            self.applySystemMuteForBreak()
                        }
                    }
                } else if autoMuteEnabled,
                          (VideoPlaybackDetector.shared.isVideoPlayingOnScreen() || AudioHALHelper.isDefaultOutputActive()) {
                    self.applySystemMuteForBreak()
                }
            }
        }
    }

    private func applySystemMuteForBreak() {
        if !Self.getSystemMute() {
            wasSystemMutedByIris = true
            UserDefaults.standard.set(true, forKey: didAutoMuteKey)
            Self.setSystemMute(true)
        }
    }

    public func resumeMediaOnBreakEnd(resumePlayback: Bool = true) {
        breakSessionToken &+= 1
        isMediaPlaying = false

        if wasSystemMutedByIris {
            Self.setSystemMute(false)
            wasSystemMutedByIris = false
            UserDefaults.standard.set(false, forKey: didAutoMuteKey)
        }

        let hadBreak = isBreakActive
        isBreakActive = false
        guard hadBreak else { return }

        let targets = pausedPlayerPaths
        let spacePIDs = pausedByAXSpacePIDs
        let axButtonPIDs = pausedByAXButtonPIDs
        let shouldResumeGlobal = pausedGlobalActiveClient
        let shouldResume = AppSettings.shared.pauseMediaOnBreak && (wasMediaPausedByBreak || !targets.isEmpty || !spacePIDs.isEmpty || !axButtonPIDs.isEmpty)

        wasMediaPausedByBreak = false
        pausedGlobalActiveClient = false
        pausedPlayerPaths.removeAll()
        pausedByAXSpacePIDs.removeAll()
        pausedByAXButtonPIDs.removeAll()

        guard shouldResume && resumePlayback else { return }

        for target in targets {
            sendCommand(UInt32(MRCommand.play.rawValue), to: target.playerPath)
        }
        if shouldResumeGlobal && targets.isEmpty {
            _ = sendCommandFn?(MRCommand.play.rawValue, nil)
        }
        if AXIsProcessTrusted() {
            for pid in axButtonPIDs {
                _ = toggleBrowserGlobalMediaControlsButton(pid: pid, targetActionTitle: "Play")
            }
            for pid in spacePIDs {
                postSpaceKey(toPID: pid)
            }
        }
    }

    // MARK: - Private MediaRemote ObjC Bridge (Safe Multi-Client Probing)

    private struct ProbedPlayingClient {
        let bundleIdentifier: String
        let title: String
        let resolvedPlayerPath: AnyObject
    }

    private func probeAllClients(
        activeAudioApps: [AudioHALHelper.ActiveAudioApplication],
        completion: @escaping (_ globalPlaying: Bool, _ activeClients: [ProbedPlayingClient], _ globalTitle: String) -> Void
    ) {
        let lock = NSLock()
        var completed = false
        let finishOnce: (Bool, [ProbedPlayingClient], String) -> Void = { globalPlaying, clients, title in
            lock.lock()
            let shouldCall = !completed
            completed = true
            lock.unlock()
            guard shouldCall else { return }
            DispatchQueue.main.async {
                completion(globalPlaying, clients, title)
            }
        }

        let group = DispatchGroup()
        var globalIsPlaying = false
        var globalTitle = ""
        var activeClientBundleID: String?
        var probedClients: [ProbedPlayingClient] = []
        let resultsLock = NSLock()

        // 1. Query global active client + its NowPlayingInfo + playbackState
        group.enter()
        fetchNowPlayingInfo { [weak self] info in
            guard let self = self else { group.leave(); return }
            let parsedRateOnly = Self.parsePlaybackInfo(info)
            resultsLock.lock()
            globalTitle = parsedRateOnly.title
            if parsedRateOnly.isPlaying {
                globalIsPlaying = true
            }
            resultsLock.unlock()

            self.fetchGlobalActiveClientBundleID { activeBID in
                resultsLock.lock()
                activeClientBundleID = activeBID
                let alreadyGlobal = globalIsPlaying
                resultsLock.unlock()
                if alreadyGlobal {
                    group.leave()
                    return
                }
                // Check MRPlaybackState explicitly in case HLS embed omitted kMRMediaRemoteNowPlayingInfoPlaybackRate
                if let activeBID = activeBID,
                   let app = NSRunningApplication.runningApplications(withBundleIdentifier: activeBID).first {
                    self.queryClientStatus(bundleIdentifier: activeBID, pid: app.processIdentifier) { playing, title, resolvedPath in
                        resultsLock.lock()
                        if playing {
                            globalIsPlaying = true
                            if globalTitle.isEmpty { globalTitle = title }
                            if let path = resolvedPath,
                               !probedClients.contains(where: { $0.bundleIdentifier == activeBID }) {
                                probedClients.append(ProbedPlayingClient(bundleIdentifier: activeBID, title: title, resolvedPlayerPath: path))
                            }
                        }
                        resultsLock.unlock()
                        group.leave()
                    }
                } else {
                    group.leave()
                }
            }
        }

        // 2. Query ALL clients from MRMediaRemoteGetNowPlayingClients + active CoreAudio apps
        group.enter()
        fetchAllRegisteredClientDescriptors { [weak self] registered in
            guard let self = self else { group.leave(); return }
            var candidates: [(bundleIdentifier: String, pid: pid_t)] = registered
            for audioApp in activeAudioApps where !candidates.contains(where: { $0.bundleIdentifier == audioApp.bundleIdentifier }) {
                candidates.append((audioApp.bundleIdentifier, audioApp.pid))
            }

            let innerGroup = DispatchGroup()
            for candidate in candidates {
                innerGroup.enter()
                self.queryClientStatus(bundleIdentifier: candidate.bundleIdentifier, pid: candidate.pid) { playing, title, resolvedPath in
                    if playing, let resolvedPath = resolvedPath {
                        resultsLock.lock()
                        if !probedClients.contains(where: { $0.bundleIdentifier == candidate.bundleIdentifier }) {
                            probedClients.append(ProbedPlayingClient(
                                bundleIdentifier: candidate.bundleIdentifier,
                                title: title,
                                resolvedPlayerPath: resolvedPath
                            ))
                        }
                        if activeClientBundleID == candidate.bundleIdentifier {
                            globalIsPlaying = true
                        }
                        resultsLock.unlock()
                    }
                    innerGroup.leave()
                }
            }
            innerGroup.notify(queue: DispatchQueue.global(qos: .userInitiated)) {
                group.leave()
            }
        }

        group.notify(queue: DispatchQueue.global(qos: .userInitiated)) {
            resultsLock.lock()
            let snapshotClients = probedClients
            let snapshotPlaying = globalIsPlaying
            let snapshotTitle = globalTitle
            resultsLock.unlock()
            finishOnce(snapshotPlaying, snapshotClients, snapshotTitle)
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.75) {
            resultsLock.lock()
            let snapshotClients = probedClients
            let snapshotPlaying = globalIsPlaying
            let snapshotTitle = globalTitle
            resultsLock.unlock()
            finishOnce(snapshotPlaying, snapshotClients, snapshotTitle)
        }
    }

    private func fetchGlobalActiveClientBundleID(completion: @escaping (String?) -> Void) {
        guard let fn = getClientFn else { completion(nil); return }
        let block: @convention(block) (AnyObject?) -> Void = { clientObj in
            let bid = (clientObj as? NSObject)?.value(forKey: "bundleIdentifier") as? String
            completion(bid)
        }
        fn(DispatchQueue.global(qos: .userInitiated), block as AnyObject)
    }

    private func fetchAllRegisteredClientDescriptors(completion: @escaping ([(bundleIdentifier: String, pid: pid_t)]) -> Void) {
        guard let fn = getClientsFn else { completion([]); return }
        let block: @convention(block) (CFArray?) -> Void = { arr in
            let objects = (arr as? [AnyObject]) ?? []
            var list: [(String, pid_t)] = []
            for obj in objects {
                guard let nsObj = obj as? NSObject,
                      let bid = nsObj.value(forKey: "bundleIdentifier") as? String,
                      !bid.isEmpty else { continue }
                let pid = (nsObj.value(forKey: "processIdentifier") as? NSNumber)?.int32Value ?? 0
                list.append((bid, pid))
            }
            completion(list)
        }
        fn(DispatchQueue.global(qos: .userInitiated), block as AnyObject)
    }

    private func resolvedBundleIdentifier(of playerPath: AnyObject) -> String? {
        guard let nsPath = playerPath as? NSObject else { return nil }
        guard let clientObj = nsPath.value(forKey: "client") as? NSObject else { return nil }
        return clientObj.value(forKey: "bundleIdentifier") as? String
    }

    private func makeRequest(forPlayerPath playerPath: AnyObject) -> AnyObject? {
        guard let reqCls = NSClassFromString("MRNowPlayingRequest") as? NSObject.Type else { return nil }
        let initSel = NSSelectorFromString("initWithPlayerPath:")
        guard class_getInstanceMethod(reqCls, initSel) != nil else { return nil }
        typealias InitReqIMP = @convention(c) (AnyObject, Selector, AnyObject?) -> AnyObject
        let allocObj = reqCls.perform(NSSelectorFromString("alloc")).takeRetainedValue()
        let imp = unsafeBitCast(class_getMethodImplementation(reqCls, initSel), to: InitReqIMP.self)
        return imp(allocObj, initSel, playerPath)
    }

    private func makeRawPlayerPath(bundleIdentifier: String, pid: pid_t) -> AnyObject? {
        guard let originCls = NSClassFromString("MROrigin") as? NSObject.Type,
              let clientCls = NSClassFromString("MRClient") as? NSObject.Type,
              let pathCls = NSClassFromString("MRPlayerPath") as? NSObject.Type else { return nil }

        let localOriginSel = NSSelectorFromString("localOrigin")
        guard class_getClassMethod(originCls, localOriginSel) != nil,
              let localOrigin = originCls.perform(localOriginSel)?.takeUnretainedValue() else { return nil }

        let clientInitSel = NSSelectorFromString("initWithProcessIdentifier:bundleIdentifier:")
        guard class_getInstanceMethod(clientCls, clientInitSel) != nil else { return nil }
        typealias InitClientIMP = @convention(c) (AnyObject, Selector, Int32, NSString) -> AnyObject
        let clientAlloc = clientCls.perform(NSSelectorFromString("alloc")).takeRetainedValue()
        let clientObj = unsafeBitCast(class_getMethodImplementation(clientCls, clientInitSel), to: InitClientIMP.self)(
            clientAlloc, clientInitSel, pid, bundleIdentifier as NSString
        )

        let pathInitSel = NSSelectorFromString("initWithOrigin:client:player:")
        guard class_getInstanceMethod(pathCls, pathInitSel) != nil else { return nil }
        typealias InitPathIMP = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?, AnyObject?) -> AnyObject
        let pathAlloc = pathCls.perform(NSSelectorFromString("alloc")).takeRetainedValue()
        return unsafeBitCast(class_getMethodImplementation(pathCls, pathInitSel), to: InitPathIMP.self)(
            pathAlloc, pathInitSel, localOrigin, clientObj, nil
        )
    }

    private func resolvePlayerPath(bundleIdentifier: String, pid: pid_t, completion: @escaping (AnyObject?) -> Void) {
        guard let rawPath = makeRawPlayerPath(bundleIdentifier: bundleIdentifier, pid: pid),
              let req = makeRequest(forPlayerPath: rawPath),
              let reqCls = NSClassFromString("MRNowPlayingRequest") else {
            completion(nil)
            return
        }
        let sel = NSSelectorFromString("nowPlayingPlayerPathOnQueue:completion:")
        guard class_getInstanceMethod(reqCls, sel) != nil else {
            completion(nil)
            return
        }
        typealias ResolveIMP = @convention(c) (AnyObject, Selector, DispatchQueue, AnyObject) -> Void
        let blk: @convention(block) (AnyObject?, NSError?) -> Void = { resolvedPath, _ in
            completion(resolvedPath)
        }
        unsafeBitCast(class_getMethodImplementation(reqCls, sel), to: ResolveIMP.self)(
            req, sel, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
        )
    }

    private func queryClientStatus(bundleIdentifier: String, pid: pid_t, completion: @escaping (Bool, String, AnyObject?) -> Void) {
        resolvePlayerPath(bundleIdentifier: bundleIdentifier, pid: pid) { [weak self] resolvedPath in
            guard let self = self,
                  let resolvedPath = resolvedPath,
                  self.resolvedBundleIdentifier(of: resolvedPath) == bundleIdentifier,
                  let req = self.makeRequest(forPlayerPath: resolvedPath),
                  let reqCls = NSClassFromString("MRNowPlayingRequest") else {
                completion(false, "", nil)
                return
            }

            let stateSel = NSSelectorFromString("requestPlaybackStateOnQueue:completion:")
            let rateSel = NSSelectorFromString("requestPlaybackRateOnQueue:completion:")
            let isPlayingSel = NSSelectorFromString("requestIsPlayingOnQueue:completion:")
            let infoSel = NSSelectorFromString("requestNowPlayingInfoOnQueue:completion:")

            let group = DispatchGroup()
            let stateLock = NSLock()
            var isPlayingFlag = false
            var playbackState: UInt32 = 0
            var playbackRate: Float = 0.0
            var title = ""

            if class_getInstanceMethod(reqCls, isPlayingSel) != nil {
                group.enter()
                typealias PlayingIMP = @convention(c) (AnyObject, Selector, DispatchQueue, AnyObject) -> Void
                let blk: @convention(block) (Bool, NSError?) -> Void = { playing, _ in
                    stateLock.lock()
                    isPlayingFlag = playing
                    stateLock.unlock()
                    group.leave()
                }
                unsafeBitCast(class_getMethodImplementation(reqCls, isPlayingSel), to: PlayingIMP.self)(
                    req, isPlayingSel, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
                )
            }

            if class_getInstanceMethod(reqCls, stateSel) != nil {
                group.enter()
                typealias StateIMP = @convention(c) (AnyObject, Selector, DispatchQueue, AnyObject) -> Void
                let blk: @convention(block) (UInt32, NSError?) -> Void = { state, _ in
                    stateLock.lock()
                    playbackState = state
                    stateLock.unlock()
                    group.leave()
                }
                unsafeBitCast(class_getMethodImplementation(reqCls, stateSel), to: StateIMP.self)(
                    req, stateSel, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
                )
            }

            if class_getInstanceMethod(reqCls, rateSel) != nil {
                group.enter()
                typealias RateIMP = @convention(c) (AnyObject, Selector, DispatchQueue, AnyObject) -> Void
                let blk: @convention(block) (Float, NSError?) -> Void = { rate, _ in
                    stateLock.lock()
                    playbackRate = rate
                    stateLock.unlock()
                    group.leave()
                }
                unsafeBitCast(class_getMethodImplementation(reqCls, rateSel), to: RateIMP.self)(
                    req, rateSel, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
                )
            }

            if class_getInstanceMethod(reqCls, infoSel) != nil {
                group.enter()
                typealias InfoIMP = @convention(c) (AnyObject, Selector, DispatchQueue, AnyObject) -> Void
                let blk: @convention(block) (CFDictionary?, NSError?) -> Void = { dict, _ in
                    if let d = dict as? [String: Any], let t = d["kMRMediaRemoteNowPlayingInfoTitle"] as? String {
                        stateLock.lock()
                        title = t
                        stateLock.unlock()
                    }
                    group.leave()
                }
                unsafeBitCast(class_getMethodImplementation(reqCls, infoSel), to: InfoIMP.self)(
                    req, infoSel, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
                )
            }

            group.notify(queue: DispatchQueue.global(qos: .userInitiated)) {
                stateLock.lock()
                let active = isPlayingFlag || playbackState == MRPlaybackStateValue.playing.rawValue || playbackRate > 0.0
                let finalTitle = title
                stateLock.unlock()
                completion(active, finalTitle, resolvedPath)
            }
        }
    }

    private func sendCommand(_ command: UInt32, to playerPath: AnyObject) {
        guard let req = makeRequest(forPlayerPath: playerPath),
              let reqCls = NSClassFromString("MRNowPlayingRequest") else { return }
        let sendSel = NSSelectorFromString("sendCommand:options:queue:completion:")
        guard class_getInstanceMethod(reqCls, sendSel) != nil else { return }
        typealias SendIMP = @convention(c) (AnyObject, Selector, UInt32, NSDictionary?, DispatchQueue, AnyObject) -> Void
        let blk: @convention(block) (AnyObject?) -> Void = { _ in }
        unsafeBitCast(class_getMethodImplementation(reqCls, sendSel), to: SendIMP.self)(
            req, sendSel, command, nil, DispatchQueue.global(qos: .userInitiated), blk as AnyObject
        )
    }

    // MARK: - Accessibility Fallback for Embedded Browser Players (No-Op unless already trusted)

    private func pauseBrowserViaAccessibility(app: AudioHALHelper.ActiveAudioApplication, sessionToken: UInt64) -> Bool {
        // Strategy A: Chromium Global Media Controls toolbar button ("Control your music, videos, and more" -> Pause)
        if toggleBrowserGlobalMediaControlsButton(pid: app.pid, targetActionTitle: "Pause") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken else { return }
                if !AudioHALHelper.isPIDOutputtingAudio(app.pid) {
                    self.wasMediaPausedByBreak = true
                    if !self.pausedByAXButtonPIDs.contains(app.pid) {
                        self.pausedByAXButtonPIDs.append(app.pid)
                    }
                }
            }
            return true
        }

        // Strategy B: Fullscreen HTML5 video (toolbar is hidden, <video> holds keyboard focus -> Space pauses cleanly)
        if isBrowserFocusedWindowFullscreen(pid: app.pid) {
            postSpaceKey(toPID: app.pid)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self = self, self.isBreakActive, self.breakSessionToken == sessionToken else { return }
                if !AudioHALHelper.isPIDOutputtingAudio(app.pid) {
                    self.wasMediaPausedByBreak = true
                    if !self.pausedByAXSpacePIDs.contains(app.pid) {
                        self.pausedByAXSpacePIDs.append(app.pid)
                    }
                }
            }
            return true
        }

        return false
    }

    private func toggleBrowserGlobalMediaControlsButton(pid: pid_t, targetActionTitle: String) -> Bool {
        let appEl = AXUIElementCreateApplication(pid)
        guard let windows = axChildren(of: appEl, attribute: kAXWindowsAttribute as CFString) else { return false }

        // Look first for an already-open media dialog or toolbar media toggle button
        for win in windows {
            if let directBtn = findAXButton(in: win, maxDepth: 6, matchingAny: [targetActionTitle]) {
                if isMediaDialogContext(directBtn) {
                    return AXUIElementPerformAction(directBtn, kAXPressAction as CFString) == .success
                }
            }
        }

        for win in windows {
            if let mediaToolbarBtn = findAXButton(in: win, maxDepth: 7, matchingAny: [
                "Control your music, videos",
                "Control your music",
                "Media controls"
            ]) {
                guard AXUIElementPerformAction(mediaToolbarBtn, kAXPressAction as CFString) == .success else { continue }
                // Briefly inspect newly opened dialog popover on next pass
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    guard let updatedWindows = self.axChildren(of: appEl, attribute: kAXWindowsAttribute as CFString) else { return }
                    for w in updatedWindows {
                        if let actionBtn = self.findAXButton(in: w, maxDepth: 8, matchingAny: [targetActionTitle]) {
                            _ = AXUIElementPerformAction(actionBtn, kAXPressAction as CFString)
                            break
                        }
                    }
                    // Dismiss popover cleanly after triggering action
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        _ = AXUIElementPerformAction(mediaToolbarBtn, kAXPressAction as CFString)
                    }
                }
                return true
            }
        }
        return false
    }

    private func isBrowserFocusedWindowFullscreen(pid: pid_t) -> Bool {
        let appEl = AXUIElementCreateApplication(pid)
        var winRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winRef) == .success,
              let win = winRef else { return false }
        var fsRef: CFTypeRef?
        let fsAttr = "AXFullScreen" as CFString
        guard AXUIElementCopyAttributeValue(win as! AXUIElement, fsAttr, &fsRef) == .success,
              let isFS = fsRef as? Bool else { return false }
        return isFS
    }

    private func postSpaceKey(toPID pid: pid_t) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 49, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: 49, keyDown: false) else { return }
        down.postToPid(pid)
        up.postToPid(pid)
    }

    private func axChildren(of element: AXUIElement, attribute: CFString) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? [AXUIElement]
    }

    private func axString(_ element: AXUIElement, attribute: CFString) -> String {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return "" }
        return value as? String ?? ""
    }

    private func isMediaDialogContext(_ btn: AXUIElement) -> Bool {
        let desc = axString(btn, attribute: kAXDescriptionAttribute as CFString)
        let title = axString(btn, attribute: kAXTitleAttribute as CFString)
        let text = "\(desc) \(title)".lowercased()
        return text == "pause" || text == "play"
    }

    private func findAXButton(in root: AXUIElement, maxDepth: Int, matchingAny needles: [String]) -> AXUIElement? {
        guard maxDepth >= 0 else { return nil }
        let role = axString(root, attribute: kAXRoleAttribute as CFString)
        if role == kAXButtonRole as String {
            let title = axString(root, attribute: kAXTitleAttribute as CFString)
            let desc = axString(root, attribute: kAXDescriptionAttribute as CFString)
            let combined = "\(title) \(desc)"
            if needles.contains(where: { combined.localizedCaseInsensitiveContains($0) }) {
                return root
            }
        }
        guard maxDepth > 0, let children = axChildren(of: root, attribute: kAXChildrenAttribute as CFString) else {
            return nil
        }
        for child in children.prefix(64) {
            if let match = findAXButton(in: child, maxDepth: maxDepth - 1, matchingAny: needles) {
                return match
            }
        }
        return nil
    }
}
