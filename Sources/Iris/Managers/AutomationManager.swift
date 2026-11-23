import Foundation
import AppKit

/// AutomationManager coordinates automation events during breaks.
/// Note: Media playback pause and resume is handled globally by `MediaPlaybackManager` via MediaRemote.framework,
/// which operates across all media apps without launching background processes or AppleScript handlers.
public final class AutomationManager {
    public static let shared = AutomationManager()

    private init() {
        // Media control is unified under MediaPlaybackManager via MediaRemote.
        // No AppleScript or app targeting is performed here to prevent unintended app launches.
    }
}
