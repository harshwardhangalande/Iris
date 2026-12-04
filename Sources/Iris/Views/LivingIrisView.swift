import SwiftUI
import AppKit

// MARK: - Shared Eye Aperture Primitive (Living Iris)
/// Renders a clipped inner eye aperture with pupil, specular catchlights, closed blink arc,
/// upper eyelid droop aperture, and optional celebration star/sparkle state.
/// Because the eyelid and pupil are clipped cleanly inside the aperture boundary, outer concentric
/// rings or spectacles around this aperture are never covered by lid animations.
public struct LivingEyeAperture: View {
    public let apertureSize: CGFloat
    public let pupilSize: CGFloat
    public let pupilColor: Color
    public let scleraColor: Color
    public let pupilOffset: CGSize
    public let eyelidOpenness: CGFloat // 1.0 = wide open, 0.45 = sleepy/relaxed
    public let isClosed: Bool
    public let isCelebratingStars: Bool
    public let starColor: Color
    public let lidStrokeColor: Color
    public let lidFillColor: Color
    public let isCapsulePupil: Bool
    public let secondaryCatchlight: Bool

    public init(
        apertureSize: CGFloat,
        pupilSize: CGFloat,
        pupilColor: Color,
        scleraColor: Color = .clear,
        pupilOffset: CGSize = .zero,
        eyelidOpenness: CGFloat = 1.0,
        isClosed: Bool = false,
        isCelebratingStars: Bool = false,
        starColor: Color = PlayfulColor.sunflower,
        lidStrokeColor: Color = PlayfulColor.slateText,
        lidFillColor: Color = Color(red: 0.14, green: 0.16, blue: 0.22),
        isCapsulePupil: Bool = false,
        secondaryCatchlight: Bool = false
    ) {
        self.apertureSize = apertureSize
        self.pupilSize = pupilSize
        self.pupilColor = pupilColor
        self.scleraColor = scleraColor
        self.pupilOffset = pupilOffset
        self.eyelidOpenness = min(1.0, max(0.0, eyelidOpenness))
        self.isClosed = isClosed
        self.isCelebratingStars = isCelebratingStars
        self.starColor = starColor
        self.lidStrokeColor = lidStrokeColor
        self.lidFillColor = lidFillColor
        self.isCapsulePupil = isCapsulePupil
        self.secondaryCatchlight = secondaryCatchlight
    }

    public var body: some View {
        ZStack {
            if scleraColor != .clear {
                Circle()
                    .fill(scleraColor)
                    .frame(width: apertureSize, height: apertureSize)
            }

            if isClosed {
                Path { path in
                    let w = apertureSize * 0.68
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: w, y: 0),
                        control: CGPoint(x: w * 0.5, y: apertureSize * 0.22)
                    )
                }
                .stroke(lidStrokeColor, style: StrokeStyle(lineWidth: max(2.0, apertureSize * 0.11), lineCap: .round))
                .frame(width: apertureSize * 0.68, height: apertureSize * 0.18)
            } else if isCelebratingStars {
                Image(systemName: "star.fill")
                    .font(.system(size: max(8, apertureSize * 0.56), weight: .bold))
                    .foregroundColor(starColor)
            } else {
                ZStack {
                    if isCapsulePupil {
                        Capsule(style: .continuous)
                            .fill(pupilColor)
                            .frame(width: pupilSize, height: pupilSize * 0.70)
                    } else {
                        Circle()
                            .fill(pupilColor)
                            .frame(width: pupilSize, height: pupilSize)
                    }

                    Circle()
                        .fill(Color.white.opacity(0.95))
                        .frame(width: max(2.0, pupilSize * 0.34), height: max(2.0, pupilSize * 0.34))
                        .offset(x: pupilSize * 0.22, y: -pupilSize * 0.20)

                    if secondaryCatchlight {
                        Circle()
                            .fill(Color.white.opacity(0.75))
                            .frame(width: max(1.5, pupilSize * 0.18), height: max(1.5, pupilSize * 0.18))
                            .offset(x: -pupilSize * 0.20, y: pupilSize * 0.20)
                    }
                }
                .offset(pupilOffset)

                // Soft crescent upper eyelid drape strictly clipped inside apertureSize
                if eyelidOpenness < 0.96 {
                    let droopFraction = (1.0 - eyelidOpenness) * 0.62
                    VStack(spacing: 0) {
                        ZStack(alignment: .bottom) {
                            Rectangle()
                                .fill(lidFillColor.opacity(0.88))
                                .frame(height: apertureSize * droopFraction)
                            Rectangle()
                                .fill(lidStrokeColor.opacity(0.55))
                                .frame(height: max(1.2, apertureSize * 0.035))
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: apertureSize, height: apertureSize)
                }
            }
        }
        .frame(width: apertureSize, height: apertureSize)
        .clipShape(Circle())
    }
}

// MARK: - Living Iris Mood Presentation Mapping (Read-Only Presentation Layer)
public struct LivingIrisMood: Equatable {
    public let title: String
    public let statusLine: String
    public let iconName: String
    public let accentColor: Color
    public let eyelidOpenness: CGFloat
    public let pupilScale: CGFloat

    public static func from(stats: DailyStats) -> LivingIrisMood {
        guard stats.hasEnoughScreenTime else {
            return LivingIrisMood(
                title: "Warming Up",
                statusLine: "Gathering today's rhythm",
                iconName: "sun.haze.fill",
                accentColor: PlayfulColor.skyBlue,
                eyelidOpenness: 0.68,
                pupilScale: 0.88
            )
        }

        switch stats.indexLevel {
        case .optimal:
            return LivingIrisMood(
                title: "Bright-eyed · Optimal",
                statusLine: "Eyes are well rested",
                iconName: "sparkles",
                accentColor: PlayfulColor.primary,
                eyelidOpenness: 1.0,
                pupilScale: 1.0
            )
        case .balanced:
            return LivingIrisMood(
                title: "Steady · Balanced",
                statusLine: "Keep catching your 20s breaks",
                iconName: "eye.fill",
                accentColor: PlayfulColor.skyBlue,
                eyelidOpenness: 0.90,
                pupilScale: 0.94
            )
        case .moderate:
            return LivingIrisMood(
                title: "Rest Soon · Moderate",
                statusLine: "Next break will recharge you",
                iconName: "moon.haze.fill",
                accentColor: PlayfulColor.secondary,
                eyelidOpenness: 0.72,
                pupilScale: 0.88
            )
        case .fatigued:
            return LivingIrisMood(
                title: "Cozy & Sleepy · Heavy Eyes",
                statusLine: "Step back for a gentle breather",
                iconName: "moon.zzz.fill",
                accentColor: PlayfulColor.softAlert,
                eyelidOpenness: 0.56,
                pupilScale: 0.82
            )
        case .notEnoughData:
            return LivingIrisMood(
                title: "Warming Up",
                statusLine: "Gathering today's rhythm",
                iconName: "sun.haze.fill",
                accentColor: PlayfulColor.skyBlue,
                eyelidOpenness: 0.68,
                pupilScale: 0.88
            )
        }
    }
}

// MARK: - Living Iris View Model (One-Shot Ring Entrance + Break-Complete Blink)
public final class LivingIrisGaugeViewModel: ObservableObject {
    @Published public var outerProgress: CGFloat = 0.0
    @Published public var middleProgress: CGFloat = 0.0
    @Published public var innerProgress: CGFloat = 0.0
    @Published public var animatedScore: Double = 0.0
    @Published public var isSparkleBurstActive: Bool = false
    @Published public var isCelebrateBlinking: Bool = false

    private var lastSeenOpenCount: Int = -1
    private var lastHandledBreakToken: Int = 0
    private var burstResetWorkItem: DispatchWorkItem?

    public init() {}

    @MainActor
    public func handleUpdate(
        targetOuter: CGFloat,
        targetMiddle: CGFloat,
        targetInner: CGFloat,
        targetScore: Double,
        openCount: Int,
        reduceMotion: Bool
    ) {
        if reduceMotion {
            outerProgress = targetOuter
            middleProgress = targetMiddle
            innerProgress = targetInner
            animatedScore = targetScore
            lastSeenOpenCount = openCount
            return
        }

        let isEntrance = (openCount != lastSeenOpenCount)
        lastSeenOpenCount = openCount

        let spring = Animation.easeInOut(duration: 0.50)

        if isEntrance {
            outerProgress = 0.0
            middleProgress = 0.0
            innerProgress = 0.0
            animatedScore = 0.0

            withAnimation(spring) {
                outerProgress = targetOuter
                animatedScore = targetScore
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                withAnimation(spring) {
                    self?.middleProgress = targetMiddle
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
                withAnimation(spring) {
                    self?.innerProgress = targetInner
                }
            }
        } else {
            withAnimation(spring) {
                outerProgress = targetOuter
                middleProgress = targetMiddle
                innerProgress = targetInner
                animatedScore = targetScore
            }
        }
    }

    @MainActor
    public func triggerBreakCompletionReactionIfNeeded(
        token: Int,
        lastCompletedAt: Date?,
        isPanelOpen: Bool,
        reduceMotion: Bool
    ) {
        guard isPanelOpen else { return }
        let isNewToken = token > lastHandledBreakToken
        let isRecentCompletion = lastCompletedAt.map { Date().timeIntervalSince($0) <= 3.5 } ?? false
        guard isNewToken || isRecentCompletion else { return }

        lastHandledBreakToken = token
        burstResetWorkItem?.cancel()

        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.15)) {
                isSparkleBurstActive = true
            }
            let work = DispatchWorkItem { [weak self] in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.isSparkleBurstActive = false
                }
            }
            burstResetWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: work)
            return
        }

        withAnimation(.easeInOut(duration: 0.09)) {
            isCelebrateBlinking = true
            isSparkleBurstActive = true
        }

        let openWork = DispatchWorkItem { [weak self] in
            withAnimation(.spring(response: 0.26, dampingFraction: 0.65)) {
                self?.isCelebrateBlinking = false
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: openWork)

        let clearSparkle = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.30)) {
                self?.isSparkleBurstActive = false
            }
        }
        burstResetWorkItem = clearSparkle
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25, execute: clearSparkle)
    }

    deinit {
        burstResetWorkItem?.cancel()
    }
}

// MARK: - Animated Pupil Score Text
private struct LivingIrisPupilScoreText: View, Animatable {
    var score: Double

    var animatableData: Double {
        get { score }
        set { score = newValue }
    }

    var body: some View {
        let clamped = min(100, max(0, Int(score.rounded())))
        HStack(alignment: .firstTextBaseline, spacing: 0.5) {
            Text("\(clamped)")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
            Text("%")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.84))
        }
    }
}

// MARK: - Shared Progress Ring Primitive (Used by Both Now Hero & Living Iris Stats Rings)
/// Renders a circular track + rounded-cap clockwise progress arc starting at 12 o'clock (-90 deg).
public struct IrisProgressRingView: View {
    public let diameter: CGFloat
    public let lineWidth: CGFloat
    public let progress: CGFloat
    public let colors: [Color]
    public let trackColor: Color
    public let glowColor: Color
    public let glowRadius: CGFloat
    public let opacity: Double

    public init(
        diameter: CGFloat,
        lineWidth: CGFloat,
        progress: CGFloat,
        colors: [Color],
        trackColor: Color,
        glowColor: Color = .clear,
        glowRadius: CGFloat = 3,
        opacity: Double = 1.0
    ) {
        self.diameter = diameter
        self.lineWidth = lineWidth
        self.progress = progress
        self.colors = colors
        self.trackColor = trackColor
        self.glowColor = glowColor
        self.glowRadius = glowRadius
        self.opacity = opacity
    }

    public var body: some View {
        let clampedProgress = min(1.0, max(0.0, progress))
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
                .frame(width: diameter, height: diameter)

            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .frame(width: diameter, height: diameter)
                .rotationEffect(.degrees(-90))
                .shadow(color: clampedProgress > 0.05 ? glowColor : .clear, radius: glowRadius)
                .opacity(opacity)
        }
    }
}

// MARK: - Living Iris Centerpiece Gauge
/// Turns the 3-ring eye health telemetry gauge into an expressive iris & pupil:
/// - Outer ring (`r = 44`): Screen Score % (Violet)
/// - Middle ring (`r = 37.5`): Break Compliance (Amber)
private final class LivingEyeMotionModel: ObservableObject {
    @Published var isBlinking: Bool = false
    @Published var pupilOffset: CGSize = .zero

    private var blinkTimer: Timer?
    private var lookTimer: Timer?
    private var blinkResetWork: DispatchWorkItem?
    private var isPointerHovering: Bool = false

    deinit {
        stopAnimations()
    }

    func resetPose(animated: Bool = false) {
        let updates = {
            self.isBlinking = false
            self.pupilOffset = .zero
        }
        if animated {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { updates() }
        } else {
            updates()
        }
    }

    func startAnimations(size: CGFloat, isEncouraging: Bool, reduceMotion: Bool) {
        stopAnimations()
        resetPose(animated: false)
        guard !reduceMotion else { return }

        scheduleNextBlink()

        lookTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self = self, !self.isPointerHovering else { return }
            if isEncouraging {
                let randomX = CGFloat.random(in: -size * 0.08...size * 0.08)
                let randomY = CGFloat.random(in: -size * 0.04...size * 0.04)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    self.pupilOffset = CGSize(width: randomX, height: randomY)
                }
            } else {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    self.pupilOffset = .zero
                }
            }
        }
    }

    func stopAnimations() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        lookTimer?.invalidate()
        lookTimer = nil
        blinkResetWork?.cancel()
        blinkResetWork = nil
        isPointerHovering = false
    }

    func updatePointerGaze(location: CGPoint?, size: CGFloat, reduceMotion: Bool) {
        guard !reduceMotion else { return }
        guard let point = location else {
            isPointerHovering = false
            withAnimation(.spring(response: 0.34, dampingFraction: 0.75)) {
                pupilOffset = .zero
            }
            return
        }
        isPointerHovering = true
        let frameSpan = max(1.0, size * 1.3)
        let normX = max(-1.0, min(1.0, ((point.x / frameSpan) - 0.5) * 2.0))
        let normY = max(-1.0, min(1.0, ((point.y / frameSpan) - 0.5) * 2.0))
        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.82)) {
            pupilOffset = CGSize(width: normX * size * 0.085, height: normY * size * 0.045)
        }
    }

    private func scheduleNextBlink() {
        blinkTimer?.invalidate()
        let nextDelay = Double.random(in: 3.2...5.8)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: nextDelay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            withAnimation(.easeInOut(duration: 0.08)) {
                self.isBlinking = true
            }
            let reset = DispatchWorkItem { [weak self] in
                withAnimation(.easeInOut(duration: 0.10)) {
                    self?.isBlinking = false
                }
                self?.scheduleNextBlink()
            }
            self.blinkResetWork = reset
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: reset)
        }
    }
}

/// Outer radial ring + LivingEyeAperture eye core used in the menu bar popover Stats tab.
/// - Outer ring (`r = 45.5`): Screen Score 0–100 (Teal/Emerald/Amber/Coral)
/// - Middle ring (`r = 38.5`): Break Compliance 0–100% (Warm Amber)
/// - Inner ring (`r = 31.5`): Micro-Habits 0–8 (Teal)
/// - Radial fibers (`Canvas`): Subtle low-opacity iris stroma texture behind rings
/// - Central pupil & eyelid aperture: Strict `Circle()` clip (`r = 25`) inside all 3 rings so
///   the eyelid never covers or obscures any rainbow ring arc.
public struct LivingIrisGaugeView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = LivingIrisGaugeViewModel()
    @StateObject private var eyeMotion = LivingEyeMotionModel()

    let displayStats: DailyStats
    let isDark: Bool
    let openCount: Int
    let isPanelOpen: Bool
    let breakCompletionToken: Int
    let lastBreakCompletedAt: Date?
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var hoverState = LivingIrisHoverState()

    public init(
        displayStats: DailyStats,
        isDark: Bool,
        openCount: Int,
        isPanelOpen: Bool,
        breakCompletionToken: Int,
        lastBreakCompletedAt: Date?,
        onTap: @escaping () -> Void
    ) {
        self.displayStats = displayStats
        self.isDark = isDark
        self.openCount = openCount
        self.isPanelOpen = isPanelOpen
        self.breakCompletionToken = breakCompletionToken
        self.lastBreakCompletedAt = lastBreakCompletedAt
        self.onTap = onTap
    }

    private var targetOuter: CGFloat {
        displayStats.hasEnoughScreenTime ? CGFloat(displayStats.eyeScore) / 100.0 : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetMiddle: CGFloat {
        displayStats.hasEnoughScreenTime
            ? (displayStats.totalBreaksScheduled > 0 ? CGFloat(displayStats.breakComplianceRatio) : 0.0)
            : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetInner: CGFloat {
        displayStats.hasEnoughScreenTime ? CGFloat(displayStats.wellnessRatio) : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetScore: Double {
        displayStats.hasEnoughScreenTime ? Double(displayStats.eyeScore) : 0.0
    }

    private var mood: LivingIrisMood {
        LivingIrisMood.from(stats: displayStats)
    }

    private var trackColor: Color {
        isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.08)
    }

    private var apertureDiameter: CGFloat { 50 }

    public var body: some View {
        let clampedGaze = CGSize(
            width: min(2.2, max(-2.2, eyeMotion.pupilOffset.width * 0.25)),
            height: min(1.8, max(-1.8, eyeMotion.pupilOffset.height * 0.25))
        )
        let totalDiameter: CGFloat = 100

        Button(action: {
            HapticFeedbackService.shared.buttonTap()
            onTap()
        }) {
            ZStack {
                // 1. Subtle Ambient Iris Halo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                mood.accentColor.opacity(hoverState.isHovered ? (isDark ? 0.24 : 0.16) : (isDark ? 0.14 : 0.10)),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 24,
                            endRadius: 56
                        )
                    )
                    .frame(width: 112, height: 112)

                // 2. Low-Opacity Stroma Fibers + Angular Gradient (strictly behind rings, never obscuring numerals)
                irisRadialFibersLayer(diameter: 96)
                    .allowsHitTesting(false)

                // 3. Three Concentric Rings (Outer Violet Score, Middle Amber Compliance, Inner Teal Habits)
                concentricRingsLayer(diameter: 94)

                // 4. Inner Pupil & Eyelid Aperture (Strictly Clipped Inside Inner Ring -> Rings Always 100% Visible)
                ZStack {
                    // Rich high-contrast pupil base (deep sapphire-obsidian ensures >10:1 white numeral contrast in light & dark)
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.08, green: 0.10, blue: 0.15),
                                    Color(red: 0.13, green: 0.16, blue: 0.23)
                                ],
                                center: .center,
                                startRadius: 4,
                                endRadius: apertureDiameter * 0.55
                            )
                        )
                        .frame(width: apertureDiameter, height: apertureDiameter)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.22),
                                    lineWidth: 1.0
                                )
                        )

                    // Subtle corneal highlight tucked along upper-right pupil rim (never overlapping center numerals)
                    if !(eyeMotion.isBlinking || vm.isCelebrateBlinking) {
                        Circle()
                            .fill(Color.white.opacity(0.45))
                            .frame(width: 4.5, height: 4.5)
                            .offset(
                                x: 14.5 + clampedGaze.width * 0.5,
                                y: -14.5 + clampedGaze.height * 0.5
                            )
                            .allowsHitTesting(false)
                    }

                    // Shared eye aperture layer (gaze shift, soft sleepy lid, or happy blink)
                    LivingEyeAperture(
                        apertureSize: apertureDiameter,
                        pupilSize: apertureDiameter * 0.78 * mood.pupilScale,
                        pupilColor: Color(red: 0.05, green: 0.06, blue: 0.10).opacity(0.65),
                        scleraColor: .clear,
                        pupilOffset: clampedGaze,
                        eyelidOpenness: mood.eyelidOpenness,
                        isClosed: eyeMotion.isBlinking || vm.isCelebrateBlinking,
                        isCelebratingStars: false,
                        lidStrokeColor: Color.white.opacity(0.88),
                        lidFillColor: Color(red: 0.17, green: 0.20, blue: 0.28),
                        secondaryCatchlight: false
                    )
                    .opacity(eyeMotion.isBlinking || vm.isCelebrateBlinking ? 1.0 : (mood.eyelidOpenness < 0.96 ? 0.95 : 0.0))

                    // Center Score Numerals (always crisp & centered inside pupil; hides only during brief 0.14s blink arc)
                    if !(eyeMotion.isBlinking || vm.isCelebrateBlinking) {
                        Group {
                            if displayStats.hasEnoughScreenTime {
                                LivingIrisPupilScoreText(score: vm.animatedScore)
                            } else {
                                Text("--")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                    .foregroundColor(.white.opacity(0.82))
                            }
                        }
                        .shadow(color: Color.black.opacity(0.55), radius: 2, y: 1)
                        .offset(y: mood.eyelidOpenness < 0.78 ? 4 : 0)
                    }
                }
                .frame(width: apertureDiameter, height: apertureDiameter)
                .clipShape(Circle())

                // 5. Heartbeat-Synced Sparkle Burst on Break Completion
                if vm.isSparkleBurstActive {
                    breakSparkleOverlay
                }
            }
            .frame(width: totalDiameter, height: totalDiameter)
            .scaleEffect(hoverState.isHovered && !reduceMotion ? 1.03 : 1.0)
            .animation(reduceMotion ? .none : .spring(response: 0.25, dampingFraction: 0.72), value: hoverState.isHovered)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoverState.isHovered = hovering
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            guard isPanelOpen && !reduceMotion else { return }
            switch phase {
            case .active(let point):
                eyeMotion.updatePointerGaze(location: point, size: totalDiameter, reduceMotion: reduceMotion)
            case .ended:
                eyeMotion.updatePointerGaze(location: nil, size: totalDiameter, reduceMotion: reduceMotion)
            }
        }
        .help("Tap eye to inspect what each iris ring measures")
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityHint("Shows what each ring means and how screen score is calculated.")
        .onAppear {
            syncStateAndMotion()
        }
        .onDisappear {
            eyeMotion.stopAnimations()
        }
        .onChange(of: isPanelOpen) { _ in
            syncStateAndMotion()
        }
        .onChange(of: openCount) { _ in
            triggerGaugeUpdate()
        }
        .onChange(of: displayStats) { _ in
            triggerGaugeUpdate()
        }
        .onChange(of: breakCompletionToken) { token in
            vm.triggerBreakCompletionReactionIfNeeded(
                token: token,
                lastCompletedAt: lastBreakCompletedAt,
                isPanelOpen: isPanelOpen,
                reduceMotion: reduceMotion
            )
        }
    }

    private func syncStateAndMotion() {
        triggerGaugeUpdate()
        if isPanelOpen && !reduceMotion {
            let encouraging = displayStats.hasEnoughScreenTime && displayStats.eyeScore >= 60 && displayStats.eyeScore < 75
            eyeMotion.startAnimations(
                size: 100,
                isEncouraging: encouraging,
                reduceMotion: reduceMotion
            )
            vm.triggerBreakCompletionReactionIfNeeded(
                token: breakCompletionToken,
                lastCompletedAt: lastBreakCompletedAt,
                isPanelOpen: isPanelOpen,
                reduceMotion: reduceMotion
            )
        } else {
            eyeMotion.stopAnimations()
            eyeMotion.resetPose(animated: false)
        }
    }

    private func triggerGaugeUpdate() {
        vm.handleUpdate(
            targetOuter: targetOuter,
            targetMiddle: targetMiddle,
            targetInner: targetInner,
            targetScore: targetScore,
            openCount: openCount,
            reduceMotion: reduceMotion
        )
    }

    private func irisRadialFibersLayer(diameter: CGFloat) -> some View {
        let fiberOpacity = isDark ? 0.15 : 0.11
        return ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            PlayfulColor.grape.opacity(fiberOpacity),
                            PlayfulColor.secondary.opacity(fiberOpacity * 0.85),
                            PlayfulColor.primary.opacity(fiberOpacity),
                            PlayfulColor.grape.opacity(fiberOpacity * 0.90),
                            PlayfulColor.secondary.opacity(fiberOpacity * 0.85),
                            PlayfulColor.primary.opacity(fiberOpacity),
                            PlayfulColor.grape.opacity(fiberOpacity)
                        ]),
                        center: .center
                    )
                )
                .frame(width: diameter, height: diameter)
                .mask(
                    Circle()
                        .strokeBorder(lineWidth: 22)
                        .frame(width: diameter, height: diameter)
                )

            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2.0, y: size.height / 2.0)
                let innerR: CGFloat = 26.5
                let outerR: CGFloat = diameter / 2.0 - 1.5
                let spokeCount = 36

                for i in 0..<spokeCount {
                    let angle = (Double(i) / Double(spokeCount)) * 2.0 * .pi
                    let cosA = cos(angle)
                    let sinA = sin(angle)
                    let start = CGPoint(x: center.x + CGFloat(cosA) * innerR, y: center.y + CGFloat(sinA) * innerR)
                    let end = CGPoint(x: center.x + CGFloat(cosA) * outerR, y: center.y + CGFloat(sinA) * outerR)
                    var path = Path()
                    path.move(to: start)
                    path.addLine(to: end)
                    let strokeColor: Color = {
                        if i % 3 == 0 { return PlayfulColor.grape }
                        if i % 3 == 1 { return PlayfulColor.secondary }
                        return PlayfulColor.primary
                    }()
                    let alpha = (i % 2 == 0) ? (isDark ? 0.18 : 0.13) : (isDark ? 0.09 : 0.07)
                    ctx.stroke(path, with: .color(strokeColor.opacity(alpha)), lineWidth: 0.9)
                }
            }
            .frame(width: diameter, height: diameter)
            .drawingGroup(opaque: false)
        }
    }

    private func concentricRingsLayer(diameter: CGFloat) -> some View {
        let inactiveDim: Double = (!timerManager.isWorkModeActive && !displayStats.hasEnoughScreenTime) ? 0.40 : 1.0
        return ZStack {
            // Outer Violet Ring (Overall Screen Score %)
            ringArc(
                diameter: diameter,
                lineWidth: 5.0,
                progress: vm.outerProgress,
                colors: [PlayfulColor.grape, PlayfulColor.grapeBevel],
                glowColor: .clear,
                opacity: (vm.outerProgress > 0.005 ? 1.0 : 0.0) * inactiveDim
            )

            // Middle Amber Ring (Break Compliance)
            ringArc(
                diameter: diameter - 14.0,
                lineWidth: 4.2,
                progress: vm.middleProgress,
                colors: [PlayfulColor.secondary, PlayfulColor.secondaryBevel],
                glowColor: .clear,
                opacity: (vm.middleProgress > 0.005 ? 1.0 : 0.0) * inactiveDim
            )

            // Inner Teal Ring (Micro-Habits 0–8)
            ringArc(
                diameter: diameter - 26.5,
                lineWidth: 3.8,
                progress: vm.innerProgress,
                colors: [PlayfulColor.primary, PlayfulColor.skyBlue],
                glowColor: .clear,
                opacity: (vm.innerProgress > 0.005 ? 1.0 : 0.0) * inactiveDim
            )
        }
    }

    private func ringArc(
        diameter: CGFloat,
        lineWidth: CGFloat,
        progress: CGFloat,
        colors: [Color],
        glowColor: Color,
        opacity: Double
    ) -> some View {
        IrisProgressRingView(
            diameter: diameter,
            lineWidth: lineWidth,
            progress: progress,
            colors: colors,
            trackColor: trackColor,
            glowColor: glowColor,
            glowRadius: 3,
            opacity: opacity
        )
    }

    private var breakSparkleOverlay: some View {
        ZStack {
            Image(systemName: "sparkle")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(PlayfulColor.secondary)
                .offset(x: -44, y: -36)
            Image(systemName: "sparkle")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(PlayfulColor.primary)
                .offset(x: 44, y: -34)
            Image(systemName: "sparkle")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(PlayfulColor.grape)
                .offset(x: 42, y: 34)
        }
        .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1.0 : 0.75)))
        .allowsHitTesting(false)
    }

    private var accessibilitySummary: String {
        let scoreText = displayStats.hasEnoughScreenTime ? "\(displayStats.eyeScore) percent" : "not enough data yet"
        let complianceText = displayStats.totalBreaksScheduled > 0
            ? "\(Int((displayStats.breakComplianceRatio * 100.0).rounded())) percent"
            : "no scheduled breaks recorded yet"
        let habitsCount = min(8, displayStats.wellnessCompleted)
        return "Living Iris gauge: \(scoreText), \(mood.title). Outer violet ring: screen score \(scoreText). Middle amber ring: break compliance \(complianceText). Inner teal ring: \(habitsCount) of 8 micro-habits."
    }
}

private final class LivingIrisHoverState: ObservableObject {
    @Published var isHovered: Bool = false
}

// MARK: - Inline 3-Ring Key Overlay (Triggered by Tapping the Living Iris)
public struct LivingIrisRingKeyView: View {
    let displayStats: DailyStats
    let isDark: Bool
    let primaryText: Color
    let secondaryText: Color
    let onDismiss: () -> Void

    public init(
        displayStats: DailyStats,
        isDark: Bool,
        primaryText: Color,
        secondaryText: Color,
        onDismiss: @escaping () -> Void
    ) {
        self.displayStats = displayStats
        self.isDark = isDark
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let compliancePct = Int((displayStats.breakComplianceRatio * 100.0).rounded())
        let habitsCount = min(8, displayStats.wellnessCompleted)

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "eye.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(PlayfulColor.primary)
                    Text("Inside the Living Iris")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                }

                Spacer()

                Button(action: {
                    HapticFeedbackService.shared.buttonTap()
                    onDismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close iris ring guide")
            }

            VStack(spacing: 6) {
                ringLegendRow(
                    shapeSymbol: "circle.fill",
                    ringOrder: "Outer Ring",
                    title: "Screen Score",
                    value: displayStats.hasEnoughScreenTime ? "\(displayStats.eyeScore)%" : "--",
                    detail: "100 pt daily baseline minus skips & overtime",
                    color: PlayfulColor.grape
                )
                ringLegendRow(
                    shapeSymbol: "triangle.fill",
                    ringOrder: "Middle Ring",
                    title: "Break Compliance",
                    value: displayStats.totalBreaksScheduled > 0 ? "\(compliancePct)%" : "--",
                    detail: displayStats.totalBreaksScheduled > 0
                        ? "\(displayStats.breaksCompleted) of \(displayStats.totalBreaksScheduled) breaks taken"
                        : "No breaks recorded yet",
                    color: PlayfulColor.secondary
                )
                ringLegendRow(
                    shapeSymbol: "diamond.fill",
                    ringOrder: "Inner Ring",
                    title: "Micro-Habits",
                    value: "\(habitsCount)/8",
                    detail: "+1 pt recovery per 2-second habit",
                    color: PlayfulColor.primary
                )
            }

            Text("Scoring: +3 pts break completed • 1st snooze free (-2 pts after) • -4/-5 pts skip")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundColor(secondaryText)
                .padding(.top, 2)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.065) : Color.black.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08), lineWidth: 0.7)
        )
    }

    private func ringLegendRow(
        shapeSymbol: String,
        ringOrder: String,
        title: String,
        value: String,
        detail: String,
        color: Color
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: shapeSymbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(color)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                    Text("(\(ringOrder))")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                }
                Text(detail)
                    .font(.system(size: 9.5, design: .rounded))
                    .foregroundColor(secondaryText)
            }

            Spacer()

            Text(value)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(color)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                .fill(color.opacity(isDark ? 0.11 : 0.08))
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Goal Presentation Formatter (Unambiguous Goal & Over-Goal Copy)
public struct IrisGoalPresentation: Equatable {
    public let primaryLabel: String
    public let badgeLabel: String
    public let isGoalHit: Bool
    public let extraBreaksCount: Int
    public let progressRatio: CGFloat

    public static func format(completed: Int, goal: Int) -> IrisGoalPresentation {
        let safeCompleted = max(0, completed)
        let safeGoal = max(1, goal)
        let ratio = min(1.0, CGFloat(safeCompleted) / CGFloat(safeGoal))

        if safeCompleted >= safeGoal {
            let extra = safeCompleted - safeGoal
            return IrisGoalPresentation(
                primaryLabel: "Goal hit · \(safeCompleted)/\(safeGoal)",
                badgeLabel: extra > 0 ? "+\(extra) extra" : "Complete",
                isGoalHit: true,
                extraBreaksCount: extra,
                progressRatio: 1.0
            )
        } else {
            let remaining = safeGoal - safeCompleted
            return IrisGoalPresentation(
                primaryLabel: "\(safeCompleted)/\(safeGoal) breaks",
                badgeLabel: "\(remaining) to go",
                isGoalHit: false,
                extraBreaksCount: 0,
                progressRatio: ratio
            )
        }
    }
}

// MARK: - Level 2 Animated Streak Flame View (Zero CPU When Panel Closed)
public struct AnimatedStreakFlameView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let streakDays: Int
    let isAnimating: Bool
    let isDark: Bool

    @StateObject private var flameState = FlamePulseState()

    public init(streakDays: Int, isAnimating: Bool, isDark: Bool) {
        self.streakDays = max(0, streakDays)
        self.isAnimating = isAnimating
        self.isDark = isDark
    }

    private var hasActiveStreak: Bool {
        streakDays > 0
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (hasActiveStreak ? PlayfulColor.secondary : Color.secondary).opacity(flameState.isGlowing ? 0.36 : 0.16),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 17
                    )
                )
                .frame(width: 30, height: 30)

            flameIcon
        }
        .frame(width: 26, height: 26)
        .onAppear {
            syncAnimation()
        }
        .onDisappear {
            flameState.isGlowing = false
        }
        .onChange(of: isAnimating) { _ in
            syncAnimation()
        }
        .onChange(of: streakDays) { _ in
            syncAnimation()
        }
    }

    @ViewBuilder
    private var flameIcon: some View {
        let base = Image(systemName: "flame.fill")
            .font(.system(size: 15.5, weight: .bold))
            .foregroundStyle(
                LinearGradient(
                    colors: hasActiveStreak
                        ? [Color(red: 1.0, green: 0.86, blue: 0.25), PlayfulColor.secondary, PlayfulColor.softAlert]
                        : [Color.secondary.opacity(0.65), Color.secondary.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

        if #available(macOS 14.0, *) {
            base
                .symbolEffect(.pulse, options: .repeating, isActive: isAnimating && !reduceMotion && hasActiveStreak)
                .scaleEffect(flameState.isGlowing && !reduceMotion && hasActiveStreak ? 1.08 : 1.0)
        } else {
            base
                .scaleEffect(flameState.isGlowing && !reduceMotion && hasActiveStreak ? 1.10 : 1.0)
        }
    }

    private func syncAnimation() {
        if isAnimating && !reduceMotion && hasActiveStreak {
            withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true)) {
                flameState.isGlowing = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.12)) {
                flameState.isGlowing = false
            }
        }
    }
}

private final class FlamePulseState: ObservableObject {
    @Published var isGlowing: Bool = false
}
