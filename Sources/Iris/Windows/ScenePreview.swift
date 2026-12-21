import AppKit
import SwiftUI

/// A visual preview owns its own lifetime and never posts break notifications.
@MainActor
final class ScenePreview {
    static let shared = ScenePreview()
    private var window: NSWindow?

    func show(settings: AppSettings, longBreak: Bool) {
        let type: BreakType = longBreak ? .longBreak : .shortBreak
        guard let screen = NSApp.keyWindow?.screen ?? NSScreen.main,
              let scene = settings.scene(for: type, at: Date()) else { return }
        dismiss()
        let panel = PreviewWindow(contentRect: screen.localFullScreenRect, styleMask: [.borderless],
                                  backing: .buffered, defer: false, screen: screen)
        panel.isReleasedWhenClosed = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.fullScreenAuxiliary, .transient]
        panel.contentView = NSHostingView(rootView: PreviewContent(
            scene: scene, type: type, animate: settings.sceneMotion, breathing: settings.showBreathingGuide,
            theme: settings.colorTheme, close: { [weak self, weak panel] in
                if self?.window === panel { self?.dismiss() }
            }))
        window = panel
        panel.makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        window?.orderOut(nil)
        window?.contentView = nil
        window = nil
    }

    private class PreviewWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_ sender: Any?) { ScenePreview.shared.dismiss() }
    }

    private struct PreviewContent: View {
        let scene: BreakScene
        let type: BreakType
        let animate: Bool
        let breathing: Bool
        let theme: IrisColorTheme
        let close: () -> Void
        private let start = Date()
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.accessibilityReduceTransparency) private var opaque
        @Environment(\.colorSchemeContrast) private var contrast

        var body: some View {
            let duration = IrisDesign.Scene.previewSeconds
            let appearance = IrisDesign.Appearance(dark: scene != .daylight, theme: theme,
                increasedContrast: contrast == .increased, reduceTransparency: opaque, reduceMotion: reduceMotion)
            TimelineView(.periodic(from: start, by: 1)) { timeline in
                let elapsed = max(0, Int(timeline.date.timeIntervalSince(start)))
                SceneBreakScreen(scene: scene, type: type, seconds: max(1, duration - elapsed),
                    progress: CGFloat(elapsed) / CGFloat(duration), guidance: type.guidanceMessages[0],
                    primary: true, breathing: breathing, animate: animate,
                    controls: Button(action: close) {
                        SceneControl(title: "Close preview", icon: "xmark", appearance: appearance)
                    }.buttonStyle(.plain).keyboardShortcut(.cancelAction), appearance: appearance)
            }
            .task {
                do { try await Task.sleep(nanoseconds: UInt64(duration) * 1_000_000_000) }
                catch { return }
                close()
            }
            .onReceive(NotificationCenter.default.publisher(for: .irisBreakStarted)) { _ in close() }
        }
    }
}
