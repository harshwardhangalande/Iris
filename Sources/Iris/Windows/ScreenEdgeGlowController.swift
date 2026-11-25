import AppKit
import SwiftUI
import Combine

final class NonInteractiveGlowPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

public final class ScreenEdgeGlowController: ObservableObject {
    public static let shared = ScreenEdgeGlowController()

    private var glowWindows: [NSWindow] = []
    @Published public private(set) var isGlowVisible: Bool = false
    @Published public private(set) var isPreviewing: Bool = false
    private var previewTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        // Observe timer remaining time to trigger glow lead time before break
        TimerManager.shared.$timeRemaining
            .receive(on: RunLoop.main)
            .sink { [weak self] remaining in
                guard let self = self else { return }
                guard !self.isPreviewing else { return }

                guard AppSettings.shared.screenEdgeGlowEnabled else {
                    if self.isGlowVisible {
                        self.hideGlow()
                    }
                    return
                }

                let state = TimerManager.shared.state
                let leadTime = Double(AppSettings.shared.screenEdgeGlowLeadTime)
                if case .working = state, remaining <= leadTime && remaining > 0 {
                    if !self.isGlowVisible {
                        self.showGlow()
                    }
                } else {
                    if self.isGlowVisible {
                        self.hideGlow()
                    }
                }
            }
            .store(in: &cancellables)

        TimerManager.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                guard !self.isPreviewing else { return }
                if case .working = state {
                    return
                }
                self.hideGlow()
            }
            .store(in: &cancellables)

        AppSettings.shared.$screenEdgeGlowEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                guard let self = self else { return }
                guard !self.isPreviewing else { return }
                if !enabled && self.isGlowVisible {
                    self.hideGlow()
                }
            }
            .store(in: &cancellables)

        AppSettings.shared.$screenEdgeGlowLeadTime
            .receive(on: RunLoop.main)
            .sink { [weak self] newLeadTime in
                guard let self = self else { return }
                guard !self.isPreviewing else { return }
                guard AppSettings.shared.screenEdgeGlowEnabled else { return }
                let state = TimerManager.shared.state
                let remaining = TimerManager.shared.timeRemaining
                if case .working = state {
                    if remaining <= Double(newLeadTime) && remaining > 0 {
                        if !self.isGlowVisible {
                            self.showGlow()
                        }
                    } else {
                        if self.isGlowVisible {
                            self.hideGlow()
                        }
                    }
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self, self.isGlowVisible else { return }
                self.hideGlow()
                self.showGlow()
            }
            .store(in: &cancellables)
    }

    public func previewGlow(duration: TimeInterval = 4.0) {
        previewTimer?.invalidate()
        isPreviewing = true
        showGlow()
        previewTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.cancelPreview()
        }
    }

    public func cancelPreview() {
        previewTimer?.invalidate()
        previewTimer = nil
        isPreviewing = false

        let state = TimerManager.shared.state
        let remaining = TimerManager.shared.timeRemaining
        let leadTime = Double(AppSettings.shared.screenEdgeGlowLeadTime)
        let enabled = AppSettings.shared.screenEdgeGlowEnabled
        if !(enabled && state == .working && remaining <= leadTime && remaining > 0) {
            hideGlow()
        }
    }

    public func showGlow() {
        guard !isGlowVisible else { return }
        isGlowVisible = true

        for screen in NSScreen.screens {
            let window = NonInteractiveGlowPanel(
                contentRect: screen.localFullScreenRect,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.ignoresMouseEvents = true // Pass all clicks directly through to underlying apps
            window.alphaValue = 0.0

            let contentView = ScreenEdgeGlowView()
            window.contentView = NSHostingView(rootView: contentView)

            window.orderFrontRegardless()
            glowWindows.append(window)

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.6
                window.animator().alphaValue = 1.0
            }
        }
    }

    public func hideGlow() {
        guard isGlowVisible else { return }
        isGlowVisible = false

        let windowsToClose = glowWindows
        glowWindows.removeAll()

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.4
            for window in windowsToClose {
                window.animator().alphaValue = 0.0
            }
        }, completionHandler: {
            for window in windowsToClose {
                window.orderOut(nil)
            }
        })
    }
}

public struct ScreenEdgeGlowView: View {
    @StateObject private var vm = ScreenEdgeGlowViewModel()

    public init() {}

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                // Top Edge Glow (Biophilic Option A Primary)
                LinearGradient(
                    stops: [
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity), location: 0.0),
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity * 0.45), location: 0.35),
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity * 0.10), location: 0.70),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 56)
                .position(x: geo.size.width / 2, y: 28)

                // Bottom Edge Glow
                LinearGradient(
                    stops: [
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity), location: 0.0),
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity * 0.45), location: 0.35),
                        .init(color: PlayfulColor.primary.opacity(vm.glowOpacity * 0.10), location: 0.70),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .bottom,
                    endPoint: .top
                )
                .frame(height: 56)
                .position(x: geo.size.width / 2, y: geo.size.height - 28)

                // Left Edge Glow
                LinearGradient(
                    stops: [
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity), location: 0.0),
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity * 0.45), location: 0.35),
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity * 0.10), location: 0.70),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 56)
                .position(x: 28, y: geo.size.height / 2)

                // Right Edge Glow
                LinearGradient(
                    stops: [
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity), location: 0.0),
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity * 0.45), location: 0.35),
                        .init(color: PlayfulColor.skyBlue.opacity(vm.glowOpacity * 0.10), location: 0.70),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .trailing,
                    endPoint: .leading
                )
                .frame(width: 56)
                .position(x: geo.size.width - 28, y: geo.size.height / 2)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                vm.glowOpacity = 0.55
            }
        }
    }
}

final class ScreenEdgeGlowViewModel: ObservableObject {
    @Published var glowOpacity: Double = 0.18
}
