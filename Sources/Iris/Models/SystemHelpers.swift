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
