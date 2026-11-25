import AppKit
import SwiftUI

final class CelebrationPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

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

        let window = CelebrationPanel(
            contentRect: primaryScreen.localFullScreenRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: primaryScreen
        )

        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false

        let celebrationView = CelebrationOverlayView { [weak self] in
            self?.dismissCelebration()
        }

        window.contentView = NSHostingView(rootView: celebrationView)
        window.orderFrontRegardless()
        self.celebrationWindow = window

        // Avoid stacking a second chime when standard break-end sound already played
        if !AppSettings.shared.playEndSound {
            AudioPlayerService.shared.playPlayfulCelebration()
        }
    }

    public func dismissCelebration() {
        guard let window = celebrationWindow else { return }
        celebrationWindow = nil
        window.orderOut(nil)
    }
}
