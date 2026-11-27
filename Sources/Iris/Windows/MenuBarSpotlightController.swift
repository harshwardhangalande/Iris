import AppKit
import SwiftUI

public enum MenuBarStatusVisibility: Equatable {
    case visible(frame: NSRect, screen: NSScreen)
    case behindNotchOrOverflow(screen: NSScreen)
    case hidden
}

public final class MenuBarSpotlightController {
    public static let shared = MenuBarSpotlightController()

    private var spotlightPanel: NSPanel?
    private var screenObserver: Any?
    private var recheckTimer: Timer?

    private init() {}

    public func beginSpotlight() {
        refreshSpotlight()
        startMonitoring()
    }

    public func endSpotlight() {
        recheckTimer?.invalidate()
        recheckTimer = nil
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
            screenObserver = nil
        }
        spotlightPanel?.contentView = nil
        spotlightPanel?.orderOut(nil)
        spotlightPanel = nil
    }

    private func startMonitoring() {
        if screenObserver == nil {
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refreshSpotlight()
            }
        }
        recheckTimer?.invalidate()
        recheckTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard OnboardingManager.shared.isPresenting,
                  OnboardingManager.shared.currentStep == .findIris else {
                self?.endSpotlight()
                return
            }
            self?.refreshSpotlight()
        }
    }

    public func refreshSpotlight() {
        guard OnboardingManager.shared.isPresenting,
              OnboardingManager.shared.currentStep == .findIris else {
            endSpotlight()
            return
        }

        let visibility = MenuBarManager.shared.statusItemVisibility()
        switch visibility {
        case .visible(let buttonFrame, let screen):
            showSpotlightPanel(below: buttonFrame, on: screen)
        case .behindNotchOrOverflow, .hidden:
            spotlightPanel?.orderOut(nil)
        }
    }

    private func showSpotlightPanel(below buttonFrame: NSRect, on screen: NSScreen) {
        let panelWidth: CGFloat = 236
        let panelHeight: CGFloat = 114
        let rawX = buttonFrame.midX - panelWidth / 2.0
        let safeMinX = screen.visibleFrame.minX + 8
        let safeMaxX = max(safeMinX, screen.visibleFrame.maxX - panelWidth - 8)
        let x = min(max(rawX, safeMinX), safeMaxX)
        let y = buttonFrame.minY - panelHeight - 4
        let rect = NSRect(x: x, y: y, width: panelWidth, height: panelHeight)
        let pointerOffsetX = min(max(buttonFrame.midX - x - panelWidth / 2.0, -panelWidth * 0.38), panelWidth * 0.38)

        let view = MenuBarSpotlightBeaconView(
            pointerOffsetX: pointerOffsetX,
            palette: AppSettings.shared.colorTheme.palette
        )

        if let panel = spotlightPanel {
            panel.contentView = NSHostingView(rootView: view)
            panel.setFrame(rect, display: true)
            panel.orderFrontRegardless()
            return
        }

        let panel = NonActivatingSpotlightPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: view)
        panel.orderFrontRegardless()
        spotlightPanel = panel
    }
}

private final class NonActivatingSpotlightPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class SpotlightBeaconAnimVM: ObservableObject {
    @Published var pulse: Bool = false
}

struct MenuBarSpotlightBeaconView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pointerOffsetX: CGFloat
    let palette: IrisThemePalette
    @StateObject private var vm = SpotlightBeaconAnimVM()

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(palette.primary.opacity(vm.pulse ? 0.12 : 0.85), lineWidth: 2.5)
                    .frame(width: 24, height: 24)
                    .scaleEffect(reduceMotion ? 1.0 : (vm.pulse ? 1.55 : 0.9))

                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(palette.primary)
            }
            .offset(x: pointerOffsetX)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                value: vm.pulse
            )

            VStack(spacing: 2) {
                Text(OnboardingStrings.spotlightCalloutTitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(colorScheme == .dark ? .white : .black)
                Text(OnboardingStrings.spotlightCalloutSub)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((colorScheme == .dark ? palette.darkElevated : palette.lightElevated).opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.primary.opacity(0.55), lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 10, y: 4)
        }
        .frame(width: 236, height: 114, alignment: .top)
        .onAppear {
            if !reduceMotion {
                vm.pulse = true
            }
        }
    }
}
