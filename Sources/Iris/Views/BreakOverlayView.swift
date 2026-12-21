import SwiftUI

private typealias Classic = IrisDesign.ClassicBreak

final class BreakOverlayViewModel: ObservableObject {
    @Published var guidanceMessage: String = ""
    @Published var pauseRemaining: Int = 3
    @Published var isSnoozeHovered: Bool = false
    @Published var isSkipHovered: Bool = false
    @Published var punchScale: CGFloat = 1.0
    @Published var lastNotchSecond: Int = -1
    @Published var revealProgress: CGFloat = 0.0
    private var pauseTimer: Timer?

    deinit {
        pauseTimer?.invalidate()
    }

    func startPauseCountdown() {
        pauseRemaining = 3
        pauseTimer?.invalidate()
        pauseTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            if self.pauseRemaining > 0 {
                self.pauseRemaining -= 1
            } else {
                timer.invalidate()
                self.pauseTimer = nil
            }
        }
    }
}

public struct BreakOverlayView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ObservedObject var timerManager: TimerManager
    @ObservedObject var settings: AppSettings
    @ObservedObject var stats: StatsManager
    @ObservedObject var wellness = WellnessManager.shared
    @StateObject private var vm = BreakOverlayViewModel()

    let scene: BreakScene?
    let breakType: BreakType
    let isPrimaryScreen: Bool

    public init(breakType: BreakType, isPrimaryScreen: Bool = true) {
        self.init(breakType: breakType, isPrimaryScreen: isPrimaryScreen,
                  timer: .shared, settings: .shared, stats: .shared)
    }

    init(breakType: BreakType, isPrimaryScreen: Bool = true,
         timer: TimerManager, settings: AppSettings, stats: StatsManager, started: Date = Date()) {
        scene = settings.scene(for: breakType, at: started)
        self.timerManager = timer
        self.settings = settings
        self.stats = stats
        self.breakType = breakType
        self.isPrimaryScreen = isPrimaryScreen
    }

    private var progress: Double {
        guard timerManager.currentBreakDuration > 0 else { return 0 }
        return 1.0 - (timerManager.timeRemaining / timerManager.currentBreakDuration)
    }

    private var formattedTime: String {
        let seconds = Int(timerManager.timeRemaining)
        if seconds >= 60 {
            return String(format: "%d:%02d", seconds / 60, seconds % 60)
        } else {
            return "\(seconds)s"
        }
    }

    public var body: some View {
        GeometryReader { geo in
            if let scene {
                sceneScreen(scene)
            } else {
                ambientScreen(geo)
            }
        }
        .overlay(alignment: .top) {
            if timerManager.isDemoBreak {
                demoBreakBanner.padding(.top, IrisDesign.Space.large)
            }
        }
        .onAppear {
            vm.guidanceMessage = ContextualCopyEngine.shared.breakGuidance(for: breakType)
            if settings.discipline == .firm && isPrimaryScreen { vm.startPauseCountdown() }
            if scene == nil {
                withAnimation(reduceMotion ? nil : Classic.reveal) {
                    vm.revealProgress = 1
                }
            }
        }
        .preferredColorScheme(scene == .daylight ? .light : .dark)
    }

    private var sceneAppearance: IrisDesign.Appearance {
        IrisDesign.Appearance(dark: scene != .daylight, theme: settings.colorTheme,
                              increasedContrast: contrast == .increased, reduceTransparency: reduceTransparency,
                              reduceMotion: reduceMotion)
    }

    private func sceneScreen(_ scene: BreakScene) -> some View {
        SceneBreakScreen(scene: scene, type: breakType, seconds: Int(timerManager.timeRemaining),
                         progress: progress, guidance: isPrimaryScreen ? vm.guidanceMessage : "Look 20 feet away into the distance",
                         primary: isPrimaryScreen, breathing: settings.showBreathingGuide,
                         animate: settings.sceneMotion, controls: actionControlsView, appearance: sceneAppearance)
            .overlay(alignment: .top) {
                if isPrimaryScreen, let text = wellness.activeMicroNotification {
                    Text(text).font(IrisDesign.Typography.heading)
                        .padding(IrisDesign.Space.regular).background(.regularMaterial, in: Capsule())
                        .padding(.top, IrisDesign.Space.regular)
                }
            }
    }

    private func ambientScreen(_ geo: GeometryProxy) -> some View {
        ZStack {
            if settings.ambientVisual == "horizon" {
                ZStack {
                    Classic.horizon
                    if contrast != .increased {
                        HorizonView(theme: settings.colorTheme, dark: true)
                            .equatable()
                            .aspectRatio(364 / 206, contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.height, alignment: .trailing)
                            .clipped()
                            .overlay(Classic.shade.opacity(0.28))
                            .overlay(LinearGradient(colors: [IrisDesign.clear, Classic.shade.opacity(0.45)],
                                                    startPoint: .center, endPoint: .bottom))
                    }
                }.ignoresSafeArea()
            } else {
                AmbientBackgroundView(theme: settings.ambientVisual)
                    .ignoresSafeArea()
            }
            Group {
                if !isPrimaryScreen {
                    secondaryDisplayView
                } else {
                    classicForegroundView(geo: geo)
                }
            }
            .scaleEffect(reduceMotion ? 1.0 : (0.95 + 0.05 * vm.revealProgress))
            .opacity(reduceMotion ? 1.0 : Double(vm.revealProgress))
            .blur(radius: reduceMotion ? 0 : (1.0 - vm.revealProgress) * 12.0)
        }
    }

    private var demoBreakBanner: some View {
        HStack(spacing: IrisDesign.Space.small) {
            Image(systemName: "sparkles")
                .font(Classic.demoIcon)
                .foregroundColor(PlayfulColor.primary)
            Text(
                settings.discipline == .firm
                    ? "5s Demo Break · Firm mode uses a 3s skip pause or Double-Esc (Esc exits demo)"
                    : "5s Demo Break · Press Esc anytime to return"
            )
            .font(Classic.demoText)
            .foregroundColor(Classic.ink.opacity(0.92))
        }
        .padding(.horizontal, IrisDesign.Space.regular)
        .padding(.vertical, IrisDesign.Space.small)
        .background(Capsule().fill(Classic.shade.opacity(0.52)))
        .overlay(Capsule().strokeBorder(Classic.ink.opacity(0.22), lineWidth: 0.8))
    }

    // MARK: - Central Break Card
    private var centralCardView: some View {
        VStack(spacing: IrisDesign.Space.large) {
            // Header Category & Subtitle
            VStack(spacing: IrisDesign.Space.small) {
                Text(breakType == .shortBreak ? "SHORT BREAK" : breakType.subtitle.uppercased())
                    .font(Classic.label)
                    .tracking(3.0)
                    .foregroundColor(Classic.ink.opacity(0.65))

                Text(breakType == .shortBreak ? "Rest your eyes" : breakType.title)
                    .font(Classic.title)
                    .lineLimit(2).minimumScaleFactor(0.65)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .foregroundColor(Classic.ink)
            }

            // Circular Countdown Ring + Concentric Guided Breathing Halo
            VStack(spacing: IrisDesign.Space.compact) {
                ZStack {
                    if settings.showBreathingGuide {
                        BreathingFocusHalo(
                            ringSize: 156,
                            primaryColor: Classic.haloStart,
                            secondaryColor: Classic.haloEnd,
                            enabled: settings.showBreathingGuide
                        )
                    }

                    Circle()
                        .stroke(Classic.ink.opacity(0.15), lineWidth: 7)
                        .frame(width: 152, height: 152)

                    Circle()
                        .trim(from: 0.0, to: CGFloat(progress))
                        .stroke(
                            LinearGradient(
                                colors: [Classic.haloStart, Classic.haloEnd],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .frame(width: 152, height: 152)
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : Classic.progress, value: progress)

                    VStack(spacing: IrisDesign.Space.tight) {
                        Text(formattedTime)
                            .font(Classic.time)
                            .foregroundColor(Classic.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                            .animation(reduceMotion ? .none : Classic.tick, value: formattedTime)

                        Text("remaining")
                            .font(Classic.caption)
                            .foregroundColor(Classic.ink.opacity(0.5))
                    }
                }

                if settings.showBreathingGuide {
                    BreathingCuePill()
                }
            }

            // Rotating Guidance Message
            Text(vm.guidanceMessage)
                .font(Classic.guidance)
                .foregroundColor(Classic.ink.opacity(0.88))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: 420)
                .lineSpacing(IrisDesign.Space.tight)
                .padding(.horizontal, IrisDesign.Space.medium)
                .accessibilityLabel(vm.guidanceMessage)
        }
        .padding(.vertical, IrisDesign.Space.roomy)
        .padding(.horizontal, IrisDesign.Space.wide + IrisDesign.Space.tight)
        .background {
            let opaque = reduceTransparency || contrast == .increased
            RoundedRectangle(cornerRadius: IrisDesign.Radius.popover, style: .continuous)
                .fill(Classic.card.opacity(opaque ? 1 : 0.88))
                .overlay(RoundedRectangle(cornerRadius: IrisDesign.Radius.popover, style: .continuous)
                    .strokeBorder(Classic.ink.opacity(contrast == .increased ? 0.85 : 0.16)))
        }
        .shadow(color: Classic.shade.opacity(0.40), radius: 30, y: 15)
    }

    // MARK: - Action Controls
    @ViewBuilder private func actionLabel(_ title: String, _ icon: String, hover: Bool = false) -> some View {
        if scene != nil {
            SceneControl(title: title, icon: icon, appearance: sceneAppearance)
        } else {
            Label(title, systemImage: icon)
                .font(IrisDesign.Typography.action)
                .foregroundStyle(IrisDesign.Scene.speck)
                .padding(.horizontal, IrisDesign.Space.regular)
                .padding(.vertical, IrisDesign.Space.small)
                .background(pillBackground(isHovered: hover))
                .overlay(pillBorder(isHovered: hover))
                .scaleEffect(!reduceMotion && hover ? 1.02 : 1)
                .animation(reduceMotion ? nil : IrisDesign.Motion.hover, value: hover)
        }
    }

    private var actionControlsView: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: IrisDesign.Space.regular) { actions }.fixedSize()
            VStack(alignment: .leading, spacing: IrisDesign.Space.small) { actions }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var actions: some View {
        if settings.discipline != .strict && settings.endBreakEarlyIfNearlyDone &&
            timerManager.timeRemaining <= 5 && timerManager.timeRemaining > 0 {
            Button { timerManager.completeBreak(type: breakType) } label: {
                actionLabel("End Break", "checkmark.circle.fill")
            }
        }
        if timerManager.canSnooze {
            Button { timerManager.snoozeBreak(seconds: 300) } label: {
                actionLabel("Snooze 5m (\(stats.remainingSnoozesToday) left)", "clock.arrow.circlepath", hover: vm.isSnoozeHovered)
            }
            .onHover { vm.isSnoozeHovered = $0 }
        }
        switch settings.discipline {
        case .gentle:
            Button {
                timerManager.skipBreak()
                BreakOverlayController.shared.dismissOverlay()
            } label: {
                actionLabel("Skip Break", "forward.fill", hover: vm.isSkipHovered)
            }
            .onHover { vm.isSkipHovered = $0 }
        case .firm:
            let waiting = vm.pauseRemaining > 0
            Button {
                guard vm.pauseRemaining <= 0 else { return }
                timerManager.skipBreak()
            } label: {
                actionLabel(waiting ? "Skip Break (\(vm.pauseRemaining)s)" : "Skip Break",
                            waiting ? "hourglass" : "forward.fill", hover: !waiting && vm.isSkipHovered)
            }
            .disabled(waiting)
            .onHover { vm.isSkipHovered = $0 }
        case .strict:
            actionLabel("Press ⌘⇧Esc to exit", "lock.fill").allowsHitTesting(false)
        }
    }

    private func pillBackground(isHovered: Bool) -> some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, alpha: 0.95)
                .clipShape(Capsule())
            Capsule()
                .fill(Classic.pill.opacity(isHovered ? 0.52 : 0.40))
            Capsule()
                .fill(Classic.ink.opacity(isHovered ? 0.14 : 0.04))
        }
    }

    private func pillBorder(isHovered: Bool) -> some View {
        Capsule()
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Classic.ink.opacity(isHovered ? 0.65 : 0.35),
                        Classic.ink.opacity(0.12),
                        Classic.ink.opacity(isHovered ? 0.35 : 0.20)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.0
            )
    }

    // MARK: - Foreground Switchers
    private func classicForegroundView(geo: GeometryProxy) -> some View {
        LiquidGlassContainerView {
            ZStack {
                centralCardView
                    .scaleEffect(min(1, max(0.45, (geo.size.height - 152) / 490), geo.size.width / 540))

                if let microText = wellness.activeMicroNotification {
                    VStack {
                        Text(microText)
                            .font(Classic.notification)
                            .foregroundColor(Classic.ink)
                            .padding(.horizontal, IrisDesign.Space.regular)
                            .padding(.vertical, IrisDesign.Space.small)
                            .liquidGlassCapsule()
                            .padding(.top, IrisDesign.Space.roomy + IrisDesign.Space.tight)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        Spacer()
                    }
                }

                VStack {
                    Spacer()
                    actionControlsView
                        .padding(.bottom, IrisDesign.Space.roomy + IrisDesign.Space.tight)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var secondaryDisplayView: some View {
        VStack(spacing: IrisDesign.Space.regular) {
            Text(breakType == .shortBreak ? "SHORT BREAK" : breakType.subtitle.uppercased())
                .font(Classic.secondaryLabel)
                .tracking(3.0)
                .foregroundColor(Classic.ink.opacity(0.65))

            Text(formattedTime)
                .font(Classic.secondaryTime)
                .foregroundColor(Classic.ink)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? .none : Classic.tick, value: formattedTime)

            Text("Look 20 feet away into the distance")
                .font(Classic.secondaryGuidance)
                .foregroundColor(Classic.ink.opacity(0.85))
        }
        .padding(IrisDesign.Space.roomy)
        .background(
            RoundedRectangle(cornerRadius: PlayfulRadius.card, style: .continuous)
                .fill(Classic.shade.opacity(0.40))
        )
    }
}

// MARK: - Guided Breathing & Eye-Focus Halo Ring
func breakBreathingMetrics(at date: Date) -> (scale: CGFloat, opacity: Double, cue: String) {
    let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12.0)
    if cycle < 4.0 {
        let p = cycle / 4.0
        let eased = 0.5 - 0.5 * cos(p * .pi)
        return (0.95 + CGFloat(eased) * 0.14, 0.16 + eased * 0.24, "Inhale · Soften gaze")
    } else if cycle < 7.0 {
        return (1.09, 0.40, "Hold · Look 20 ft away")
    } else {
        let p = (cycle - 7.0) / 5.0
        let eased = 0.5 - 0.5 * cos(p * .pi)
        return (1.09 - CGFloat(eased) * 0.14, 0.40 - eased * 0.24, "Exhale · Relax eyes")
    }
}

private struct BreathingFocusHalo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ringSize: CGFloat
    let primaryColor: Color
    let secondaryColor: Color
    let enabled: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !enabled)) { timeline in
            let metrics = reduceMotion
                ? (scale: CGFloat(1.03), opacity: 0.24, cue: "Look 20 ft away")
                : breakBreathingMetrics(at: timeline.date)

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [primaryColor.opacity(metrics.opacity * 0.55), secondaryColor.opacity(0.02), IrisDesign.clear],
                            center: .center,
                            startRadius: ringSize * 0.35,
                            endRadius: ringSize * 0.64
                        )
                    )
                    .frame(width: ringSize * 1.24, height: ringSize * 1.24)
                    .scaleEffect(metrics.scale)

                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [primaryColor.opacity(metrics.opacity), secondaryColor.opacity(metrics.opacity * 0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .frame(width: ringSize + 12, height: ringSize + 12)
                    .scaleEffect(metrics.scale)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct BreathingCuePill: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: reduceMotion)) { timeline in
            let cue = reduceMotion ? "Look 20 ft away" : breakBreathingMetrics(at: timeline.date).cue
            Text(cue)
                .font(Classic.cue)
                .foregroundColor(Classic.ink.opacity(0.80))
                .padding(.horizontal, IrisDesign.Space.compact)
                .padding(.vertical, IrisDesign.Space.tight)
                .background(
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .fill(Classic.ink.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                .stroke(Classic.ink.opacity(0.12), lineWidth: 0.8)
                        )
                )
        }
        .allowsHitTesting(false)
    }
}
