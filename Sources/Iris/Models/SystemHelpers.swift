import AppKit
import CoreAudio
import Foundation

/// Shared CoreAudio Hardware Abstraction Layer helpers for microphone/output detection and mute control.
public enum AudioHALHelper {
    public static func defaultDeviceID(selector: AudioObjectPropertySelector) -> AudioDeviceID? {
        var addr = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dev: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let err = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        guard err == noErr, dev != kAudioDeviceUnknown else { return nil }
        return dev
    }

    public static func isDefaultInputActive() -> Bool {
        isDeviceRunning(selector: kAudioHardwarePropertyDefaultInputDevice)
    }

    public static func isDefaultOutputActive() -> Bool {
        isDeviceRunning(selector: kAudioHardwarePropertyDefaultOutputDevice)
    }

    private static func isDeviceRunning(selector: AudioObjectPropertySelector) -> Bool {
        guard let dev = defaultDeviceID(selector: selector) else { return false }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var running: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let err = AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running)
        return err == noErr && running != 0
    }

    public struct ActiveAudioApplication: Equatable {
        public let pid: pid_t
        public let bundleIdentifier: String
        public let localizedName: String
    }

    /// Queries CoreAudio process objects (macOS 14.2+) to identify which running apps are actively outputting audio.
    public static func activeAudioOutputApplications() -> [ActiveAudioApplication] {
        guard #available(macOS 14.2, *) else { return [] }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        let sizeStatus = AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size)
        guard sizeStatus == noErr, size > 0 else { return [] }

        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var processObjects = [AudioObjectID](repeating: 0, count: count)
        let dataStatus = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &processObjects)
        guard dataStatus == noErr else { return [] }

        var results: [ActiveAudioApplication] = []
        var seenPIDs = Set<pid_t>()

        for procObj in processObjects {
            var runOutAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningOutput,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var isOut: UInt32 = 0
            var outSize = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(procObj, &runOutAddr, 0, nil, &outSize, &isOut) == noErr, isOut != 0 else {
                continue
            }

            var pidAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyPID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var pid: pid_t = 0
            var pidSize = UInt32(MemoryLayout<pid_t>.size)
            guard AudioObjectGetPropertyData(procObj, &pidAddr, 0, nil, &pidSize, &pid) == noErr, pid > 0 else {
                continue
            }

            var bidAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyBundleID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var bidRef: Unmanaged<CFString>?
            var bidSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            let rawBundleID = AudioObjectGetPropertyData(procObj, &bidAddr, 0, nil, &bidSize, &bidRef) == noErr
                ? (bidRef?.takeRetainedValue() as String? ?? "")
                : ""

            if let resolved = resolveParentApplication(forPID: pid, rawBundleID: rawBundleID),
               !seenPIDs.contains(resolved.pid) {
                seenPIDs.insert(resolved.pid)
                results.append(resolved)
            }
        }
        return results
    }

    public static func isPIDOutputtingAudio(_ targetPID: pid_t) -> Bool {
        activeAudioOutputApplications().contains { $0.pid == targetPID }
    }

    public static func isBundleOutputtingAudio(_ bundleIdentifier: String) -> Bool {
        activeAudioOutputApplications().contains { $0.bundleIdentifier == bundleIdentifier }
    }

    /// Resolves Chromium/WebKit helper audio PIDs back to their user-facing host .app bundle.
    public static func resolveParentApplication(forPID pid: pid_t, rawBundleID: String) -> ActiveAudioApplication? {
        var curPID = pid
        for _ in 0..<8 {
            if let app = NSRunningApplication(processIdentifier: curPID),
               let bundleID = app.bundleIdentifier,
               app.activationPolicy == .regular {
                return ActiveAudioApplication(
                    pid: app.processIdentifier,
                    bundleIdentifier: bundleID,
                    localizedName: app.localizedName ?? bundleID
                )
            }
            guard let nextParent = parentPID(of: curPID), nextParent > 1, nextParent != curPID else {
                break
            }
            curPID = nextParent
        }

        // XPC services launched by launchd (e.g. WebKit.GPU / SafariPlatformSupport) lack a regular ppid chain.
        if rawBundleID.hasPrefix("com.apple.WebKit") {
            let safari = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Safari").first
            let target = safari ?? NSWorkspace.shared.frontmostApplication
            if let app = target, let bid = app.bundleIdentifier {
                return ActiveAudioApplication(
                    pid: app.processIdentifier,
                    bundleIdentifier: bid,
                    localizedName: app.localizedName ?? "Safari"
                )
            }
        }

        for suffix in [".helper.renderer", ".helper.plugin", ".helper", ".Helper"] {
            if rawBundleID.hasSuffix(suffix) {
                let parentBid = String(rawBundleID.dropLast(suffix.count))
                if let app = NSRunningApplication.runningApplications(withBundleIdentifier: parentBid).first {
                    return ActiveAudioApplication(
                        pid: app.processIdentifier,
                        bundleIdentifier: parentBid,
                        localizedName: app.localizedName ?? parentBid
                    )
                }
            }
        }

        if let direct = NSRunningApplication(processIdentifier: pid), let bid = direct.bundleIdentifier {
            return ActiveAudioApplication(
                pid: direct.processIdentifier,
                bundleIdentifier: bid,
                localizedName: direct.localizedName ?? bid
            )
        }
        return nil
    }

    private static func parentPID(of pid: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        var size = MemoryLayout<kinfo_proc>.size
        guard sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        return info.kp_eproc.e_ppid
    }

    public static func getSystemOutputMute() -> Bool {
        guard let dev = defaultDeviceID(selector: kAudioHardwarePropertyDefaultOutputDevice) else { return false }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let err = AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &muted)
        return err == noErr && muted != 0
    }

    public static func setSystemOutputMute(_ muted: Bool) {
        guard let dev = defaultDeviceID(selector: kAudioHardwarePropertyDefaultOutputDevice) else { return }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var val: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectSetPropertyData(dev, &addr, 0, nil, size, &val)
    }
}

/// Shared locale-independent POSIX formatters for internal date keys and HH:mm comparisons.
public enum POSIXDateFormatters {
    public static let gregorianCalendar = Calendar(identifier: .gregorian)

    public static let yyyyMMdd: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = gregorianCalendar
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    public static let yyyyMM: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = gregorianCalendar
        f.dateFormat = "yyyy-MM"
        return f
    }()

    public static let hhmm: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = gregorianCalendar
        f.dateFormat = "HH:mm"
        return f
    }()
}

/// Multi-display coordinate safety helper: avoids AppKit's double-offset when passing both a global rect and `screen:`.
public extension NSScreen {
    func localContentRect(forGlobalRect globalRect: NSRect) -> NSRect {
        NSRect(
            x: globalRect.origin.x - frame.origin.x,
            y: globalRect.origin.y - frame.origin.y,
            width: globalRect.size.width,
            height: globalRect.size.height
        )
    }

    var localFullScreenRect: NSRect {
        NSRect(origin: .zero, size: frame.size)
    }
}
