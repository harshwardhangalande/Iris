import AppKit
import SwiftUI

public final class CelebrationOverlayController {
    public static let shared = CelebrationOverlayController()

    private var celebrationWindow: NSWindow?

    private init() {
        NotificationCenter.default.addObserver(
            forName: .irisBreakCompleted,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleBreakEnded()
        }
    }

    private func handleBreakEnded() {
        guard AppSettings.shared.uiStyle == .playful else { return }

        // Suppress celebrations during meetings and screen sharing
        MeetingDetector.shared.checkStatus()
        guard !MeetingDetector.shared.isMeetingOrRecordingActive else { return }

        // Suppress if video is actively playing on screen
        if AppSettings.shared.autoMuteSoundWhenVideoPlaying && VideoPlaybackDetector.shared.isVideoPlayingOnScreen() {
            return
        }

        presentCelebration()
    }

    public func presentCelebration() {
        dismissCelebration()

        guard let primaryScreen = NSScreen.screens.first else { return }

        let window = NSWindow(
            contentRect: primaryScreen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: primaryScreen
        )

        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false

        let celebrationView = CelebrationOverlayView { [weak self] in
            self?.dismissCelebration()
        }

        window.contentView = NSHostingView(rootView: celebrationView)
        window.makeKeyAndOrderFront(nil)
        self.celebrationWindow = window

        // Play playful completion sound
        AudioPlayerService.shared.playPlayfulCelebration()
    }

    public func dismissCelebration() {
        guard let window = celebrationWindow else { return }
        celebrationWindow = nil
        window.orderOut(nil)
    }
}
