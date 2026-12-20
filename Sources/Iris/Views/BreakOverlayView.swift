import SwiftUI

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

    let breakType: BreakType
    let isPrimaryScreen: Bool

    public init(breakType: BreakType, isPrimaryScreen: Bool = true) {
        self.init(breakType: breakType, isPrimaryScreen: isPrimaryScreen,
                  timer: .shared, settings: .shared, stats: .shared)
    }

    init(breakType: BreakType, isPrimaryScreen: Bool = true,
         timer: TimerManager, settings: AppSettings, stats: StatsManager) {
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
            let bannerHeight = max(430, min(540, geo.size.height * 0.52))

            ZStack {
                // 1. Background according to Break Style
                if settings.breakStyle == "splitScreen" {
                    // Low-halation graphite slate backdrop (avoids harsh pure black/white contrast)
                    PlayfulColor.slateBevel
                        .ignoresSafeArea()

                    // Horizontal Tactile Banner Splitting the Screen Horizontally (Perfect Vertical Center)
                    VStack {
                        Spacer()
                        ZStack {
                            // Tactile physical texture canvas (Leather, Linen, Cutting Mat, Brushed Metal)
                            TacticalTextureCanvas(texture: settings.screenTexture, colorName: settings.textureColor)

                            // Top & Bottom stitched dashed lines with indented groove
                            VStack {
                                HStack {
                                    Rectangle()
                                        .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 6]))
                                        .frame(height: 2)
                                }
                                .padding(.top, 16)

                                Spacer()

                                HStack {
                                    Rectangle()
                                        .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 6]))
                                        .frame(height: 2)
                                }
                                .padding(.bottom, 16)
                            }
                        }
                        .frame(width: geo.size.width, height: bannerHeight)
                        .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
                        .shadow(color: Color.black.opacity(0.40), radius: 24, y: -12)
                        Spacer()
                    }
                    .ignoresSafeArea()
                } else if settings.ambientVisual == "horizon" {
                    ZStack {
                        Color(red: 0.045, green: 0.09, blue: 0.105)
                        if contrast != .increased {
                            HorizonView(theme: settings.colorTheme, dark: true)
                                .equatable()
                                .aspectRatio(364 / 206, contentMode: .fill)
                                .frame(width: geo.size.width, height: geo.size.height, alignment: .trailing)
                                .clipped()
                                .overlay(Color.black.opacity(0.28))
                                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.45)],
                                                        startPoint: .center, endPoint: .bottom))
                        }
                    }.ignoresSafeArea()
                } else {
                    AmbientBackgroundView(theme: settings.ambientVisual)
                        .ignoresSafeArea()
                }

                // 2. Foreground Content Layer with smooth Frosted Blur-to-Calm entrance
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

                if timerManager.isDemoBreak {
                    VStack {
                        demoBreakBanner
                            .padding(.top, 28)
                        Spacer()
                    }
                }
            }
        }
        .onAppear {
            vm.guidanceMessage = ContextualCopyEngine.shared.breakGuidance(for: breakType)
            if settings.discipline == .firm { vm.startPauseCountdown() }
            if reduceMotion {
                vm.revealProgress = 1.0
            } else {
                vm.revealProgress = 0.0
                withAnimation(.spring(response: 0.56, dampingFraction: 0.86)) {
                    vm.revealProgress = 1.0
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var demoBreakBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(PlayfulColor.primary)
            Text(
                settings.discipline == .firm
                    ? "5s Demo Break · Firm mode uses a 3s skip pause or Double-Esc (Esc exits demo)"
                    : "5s Demo Break · Press Esc anytime to return"
            )
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundColor(.white.opacity(0.92))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.black.opacity(0.52)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8))
    }

    // MARK: - Central Break Card
    private var centralCardView: some View {
        VStack(spacing: 22) {
            // Header Category & Subtitle
            VStack(spacing: 6) {
                Text(breakType == .shortBreak ? "SHORT BREAK" : breakType.subtitle.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(3.0)
                    .foregroundColor(.white.opacity(0.65))

                Text(breakType == .shortBreak ? "Rest your eyes" : breakType.title)
                    .font(.system(size: 34, weight: .medium, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.65)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .foregroundColor(.white)
            }

            // Circular Countdown Ring + Concentric Guided Breathing Halo
            VStack(spacing: 12) {
                ZStack {
                    if settings.showBreathingGuide {
                        BreathingFocusHalo(
                            ringSize: 156,
                            primaryColor: Color(red: 0.10, green: 0.85, blue: 0.80),
                            secondaryColor: Color(red: 0.20, green: 0.95, blue: 0.70),
                            enabled: settings.showBreathingGuide
                        )
                    }

                    Circle()
                        .stroke(Color.white.opacity(0.15), lineWidth: 7)
                        .frame(width: 152, height: 152)

                    Circle()
                        .trim(from: 0.0, to: CGFloat(progress))
                        .stroke(
                            LinearGradient(
                                colors: [Color(red: 0.10, green: 0.85, blue: 0.80), Color(red: 0.20, green: 0.95, blue: 0.70)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .frame(width: 152, height: 152)
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 1.0), value: progress)

                    VStack(spacing: 3) {
                        Text(formattedTime)
                            .font(.system(size: 40, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                            .animation(reduceMotion ? .none : .spring(response: 0.25, dampingFraction: 0.8), value: formattedTime)

                        Text("remaining")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }

                if settings.showBreathingGuide {
                    BreathingCuePill()
                }
            }

            // Rotating Guidance Message
            Text(vm.guidanceMessage)
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .foregroundColor(.white.opacity(0.88))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: 420)
                .lineSpacing(4)
                .padding(.horizontal, 20)
                .accessibilityLabel(vm.guidanceMessage)
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 44)
        .background {
            let opaque = reduceTransparency || contrast == .increased
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color(red: 0.05, green: 0.10, blue: 0.12).opacity(opaque ? 1 : 0.88))
                .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(Color.white.opacity(contrast == .increased ? 0.85 : 0.16)))
        }
        .shadow(color: .black.opacity(0.40), radius: 30, y: 15)
    }

    // MARK: - Action Controls
    private var actionControlsView: some View {
        HStack(spacing: 16) {
            if settings.discipline != .strict && settings.endBreakEarlyIfNearlyDone && timerManager.timeRemaining <= 5 && timerManager.timeRemaining > 0 {
                Button(action: {
                    timerManager.completeBreak(type: breakType)
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                        Text("End Break")
                    }
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.95))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(pillBackground(isHovered: false))
                    .overlay(pillBorder(isHovered: false))
                    .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
            }

            // Snooze Button
            if timerManager.canSnooze {
                Button(action: {
                    timerManager.snoozeBreak(seconds: 300)
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 12))
                        Text("Snooze 5m (\(stats.remainingSnoozesToday) left)")
                    }
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(pillBackground(isHovered: vm.isSnoozeHovered))
                    .overlay(pillBorder(isHovered: vm.isSnoozeHovered))
                    .shadow(color: Color.black.opacity(vm.isSnoozeHovered ? 0.35 : 0.22), radius: vm.isSnoozeHovered ? 12 : 8, y: 4)
                    .scaleEffect(!reduceMotion && vm.isSnoozeHovered ? 1.02 : 1.0, anchor: .center)
                    .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.75), value: vm.isSnoozeHovered)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    vm.isSnoozeHovered = hovering
                }
            }

            // Skip Button based on Discipline
            switch settings.discipline {
            case .gentle:
                Button(action: {
                    timerManager.skipBreak()
                    BreakOverlayController.shared.dismissOverlay()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 10))
                        Text("Skip Break")
                    }
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(pillBackground(isHovered: vm.isSkipHovered))
                    .overlay(pillBorder(isHovered: vm.isSkipHovered))
                    .shadow(color: Color.black.opacity(vm.isSkipHovered ? 0.35 : 0.22), radius: vm.isSkipHovered ? 12 : 8, y: 4)
                    .scaleEffect(!reduceMotion && vm.isSkipHovered ? 1.02 : 1.0, anchor: .center)
                    .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.75), value: vm.isSkipHovered)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    vm.isSkipHovered = hovering
                }

            case .firm:
                Button(action: {
                    guard vm.pauseRemaining <= 0 else { return }
                    timerManager.skipBreak()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: vm.pauseRemaining > 0 ? "hourglass" : "circle")
                            .font(.system(size: 10, weight: .bold))
                        if vm.pauseRemaining > 0 {
                            Text("Skip Break (\(vm.pauseRemaining)s)")
                        } else {
                            Text("Skip Break")
                        }
                    }
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(vm.pauseRemaining > 0 ? 0.55 : 0.85))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(pillBackground(isHovered: vm.pauseRemaining <= 0 && vm.isSkipHovered))
                    .overlay(pillBorder(isHovered: vm.pauseRemaining <= 0 && vm.isSkipHovered))
                    .shadow(color: Color.black.opacity(vm.isSkipHovered ? 0.35 : 0.22), radius: vm.isSkipHovered ? 12 : 8, y: 4)
                    .scaleEffect(!reduceMotion && vm.pauseRemaining <= 0 && vm.isSkipHovered ? 1.02 : 1.0, anchor: .center)
                    .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.75), value: vm.isSkipHovered)
                }
                .buttonStyle(.plain)
                .disabled(vm.pauseRemaining > 0)
                .onHover { hovering in
                    vm.isSkipHovered = hovering
                }

            case .strict:
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                    Text("Press ⌘⇧Esc to exit")
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.95))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(pillBackground(isHovered: false))
                .overlay(pillBorder(isHovered: false))
                .allowsHitTesting(false)
            }
        }
    }

    private func pillBackground(isHovered: Bool) -> some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, alpha: 0.95)
                .clipShape(Capsule())
            Capsule()
                .fill(Color(red: 0.13, green: 0.13, blue: 0.15).opacity(isHovered ? 0.52 : 0.40))
            Capsule()
                .fill(Color.white.opacity(isHovered ? 0.14 : 0.04))
        }
    }

    private func pillBorder(isHovered: Bool) -> some View {
        Capsule()
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isHovered ? 0.65 : 0.35),
                        Color.white.opacity(0.12),
                        Color.white.opacity(isHovered ? 0.35 : 0.20)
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
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .liquidGlassCapsule()
                            .padding(.top, 36)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        Spacer()
                    }
                }

                VStack {
                    Spacer()
                    actionControlsView
                        .padding(.bottom, 36)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var secondaryDisplayView: some View {
        VStack(spacing: 16) {
            Text(breakType == .shortBreak ? "SHORT BREAK" : breakType.subtitle.uppercased())
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(3.0)
                .foregroundColor(.white.opacity(0.65))

            Text(formattedTime)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? .none : .spring(response: 0.25, dampingFraction: 0.8), value: formattedTime)

            Text("Look 20 feet away into the distance")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
        }
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: PlayfulRadius.card, style: .continuous)
                .fill(Color.black.opacity(0.40))
        )
    }
}

// MARK: - Guided Breathing & Eye-Focus Halo Ring
private func breakBreathingMetrics(at date: Date) -> (scale: CGFloat, opacity: Double, cue: String) {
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
                            colors: [primaryColor.opacity(metrics.opacity * 0.55), secondaryColor.opacity(0.02), Color.clear],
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
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.80))
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 0.8)
                        )
                )
        }
        .allowsHitTesting(false)
    }
}
