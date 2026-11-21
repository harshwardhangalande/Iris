import Foundation
import AppKit

import Foundation
import AppKit

public final class AutomationManager {
    public static let shared = AutomationManager()

    private let lock = NSLock()
    private var wasSpotifyPlayingBeforeBreak = false
    private var wasAppleMusicPlayingBeforeBreak = false

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBreakStarted(_:)),
            name: .irisBreakStarted,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBreakEnded),
            name: .irisBreakEnded,
            object: nil
        )
    }

    @objc private func handleBreakStarted(_ notification: Notification) {
        pauseMediaPlayback()
    }

    @objc private func handleBreakEnded() {
        resumeMediaPlayback()
    }

    private func pauseMediaPlayback() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            // Check Spotify
            let spotifyScript = """
            if application "Spotify" is running then
                tell application "Spotify"
                    if player state is playing then
                        pause
                        return true
                    end if
                end tell
            end if
            return false
            """
            if let appleScript = NSAppleScript(source: spotifyScript) {
                var error: NSDictionary?
                let result = appleScript.executeAndReturnError(&error)
                if result.booleanValue {
                    self.lock.lock()
                    self.wasSpotifyPlayingBeforeBreak = true
                    self.lock.unlock()
                }
            }

            // Check Apple Music
            let musicScript = """
            if application "Music" is running then
                tell application "Music"
                    if player state is playing then
                        pause
                        return true
                    end if
                end tell
            end if
            return false
            """
            if let appleScript = NSAppleScript(source: musicScript) {
                var error: NSDictionary?
                let result = appleScript.executeAndReturnError(&error)
                if result.booleanValue {
                    self.lock.lock()
                    self.wasAppleMusicPlayingBeforeBreak = true
                    self.lock.unlock()
                }
            }
        }
    }

    private func resumeMediaPlayback() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            self.lock.lock()
            let resumeSpotify = self.wasSpotifyPlayingBeforeBreak
            self.wasSpotifyPlayingBeforeBreak = false
            let resumeMusic = self.wasAppleMusicPlayingBeforeBreak
            self.wasAppleMusicPlayingBeforeBreak = false
            self.lock.unlock()

            if resumeSpotify {
                let script = """
                if application "Spotify" is running then
                    tell application "Spotify" to play
                end if
                """
                if let appleScript = NSAppleScript(source: script) {
                    var error: NSDictionary?
                    appleScript.executeAndReturnError(&error)
                }
            }

            if resumeMusic {
                let script = """
                if application "Music" is running then
                    tell application "Music" to play
                end if
                """
                if let appleScript = NSAppleScript(source: script) {
                    var error: NSDictionary?
                    appleScript.executeAndReturnError(&error)
                }
            }
        }
    }
}
