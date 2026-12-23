import AppKit
import SwiftUI

// MARK: - Single-Clock Playback Controller for Live & Preview Orb Playback
public final class PostureRiseOrbClockController: ObservableObject {
    public enum Phase: Equatable {
        case entering(startedAt: Date)
        case parked
        case exiting(startedAt: Date)
        case finished
    }

    @Published public private(set) var phase: Phase = .finished
    @Published public var isPausedByInteraction: Bool = false

    private var hasFiredPopHaptic: Bool = false
    private var isContinuousOneShot: Bool = true
    private var onScreenDuration: TimeInterval = PostureRiseOrbKinematics.totalDuration
    private var holdWakeWork: DispatchWorkItem?
    private var oneShotFinishWork: DispatchWorkItem?
    private var oneShotCompletion: (() -> Void)?
    private var resumeAutoHideWork: DispatchWorkItem?
    private var exitCompletion: (() -> Void)?
    private var exitTimeoutWork: DispatchWorkItem?
    private var lastKind: String = "posture"
    private var lastReduceMotion: Bool = false

    deinit {
        stopAll()
    }

    private static func endingDuration(for totalDuration: TimeInterval, reduceMotion: Bool) -> TimeInterval {
        if reduceMotion {
            return totalDuration <= 1.25 ? 0.14 : 0.20
        }
        if totalDuration <= 1.25 {
            return 0.45
        } else if totalDuration <= 2.25 {
            return 0.65
        } else {
            return PostureRiseOrbKinematics.totalDuration - PostureRiseOrbKinematics.exitStartTime
        }
    }

    public var isTimelineActive: Bool {
        guard !isPausedByInteraction else { return false }
        switch phase {
        case .entering, .exiting:
            return true
        case .parked, .finished:
            return false
        }
    }

    public func startEntrance(
        kind: String,
        reduceMotion: Bool,
        continuousOneShot: Bool = true,
        totalDuration: TimeInterval = PostureRiseOrbKinematics.totalDuration,
        onOneShotFinished: (() -> Void)? = nil
    ) {
        stopAll()
        lastKind = kind
        lastReduceMotion = reduceMotion
        isContinuousOneShot = continuousOneShot
        onScreenDuration = max(WellnessPopupMetrics.minDuration, totalDuration)
        oneShotCompletion = onOneShotFinished
        isPausedByInteraction = false
        hasFiredPopHaptic = false
        phase = .entering(startedAt: Date())

        if continuousOneShot {
            scheduleCompletionTimers(reduceMotion: reduceMotion, fromElapsed: 0)
        }
    }

    /// Updates `On-screen time` dynamically or starts closing once a position-slider drag ends.
    public func scheduleRemainingExit(
        totalDuration: TimeInterval,
        reduceMotion: Bool,
        completion: @escaping () -> Void
    ) {
        holdWakeWork?.cancel()
        holdWakeWork = nil
        oneShotFinishWork?.cancel()
        oneShotFinishWork = nil
        resumeAutoHideWork?.cancel()
        resumeAutoHideWork = nil

        onScreenDuration = max(WellnessPopupMetrics.minDuration, totalDuration)
        lastReduceMotion = reduceMotion
        isContinuousOneShot = true
        oneShotCompletion = completion

        switch phase {
        case .exiting:
            exitCompletion = completion
        case .finished:
            break
        case .parked:
            let exitWin = Self.endingDuration(for: onScreenDuration, reduceMotion: reduceMotion)
            let waitBeforeExit = max(0.08, onScreenDuration - exitWin - PostureRiseOrbKinematics.parkHoldTime)
            let wake = DispatchWorkItem { [weak self] in
                guard let self, !self.isPausedByInteraction else { return }
                let finishCb = self.oneShotCompletion
                self.oneShotFinishWork?.cancel()
                self.oneShotFinishWork = nil
                self.oneShotCompletion = nil
                self.beginExitSequence(reduceMotion: reduceMotion) {
                    finishCb?()
                }
            }
            holdWakeWork = wake
            DispatchQueue.main.asyncAfter(deadline: .now() + waitBeforeExit, execute: wake)
        case .entering(let startedAt):
            let elapsedReal = max(0, Date().timeIntervalSince(startedAt))
            if onScreenDuration <= PostureRiseOrbKinematics.totalDuration + 0.05 && elapsedReal >= PostureRiseOrbKinematics.parkHoldTime * 0.7 {
                beginExitSequence(reduceMotion: reduceMotion, completion: completion)
            } else {
                scheduleCompletionTimers(reduceMotion: reduceMotion, fromElapsed: elapsedReal)
            }
        }
    }

    private func scheduleCompletionTimers(reduceMotion: Bool, fromElapsed: TimeInterval) {
        let remainingTotal = max(0.05, onScreenDuration - fromElapsed)
        let work = DispatchWorkItem { [weak self] in
            self?.finishOneShotIfNeeded()
        }
        oneShotFinishWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + remainingTotal + 0.05, execute: work)

        let extraHold = onScreenDuration - PostureRiseOrbKinematics.totalDuration
        if extraHold > 0.05 {
            let exitWin = Self.endingDuration(for: onScreenDuration, reduceMotion: reduceMotion)
            let exitStartAt = max(PostureRiseOrbKinematics.parkHoldTime, onScreenDuration - exitWin)
            let exitAfter = max(0.05, exitStartAt - fromElapsed)
            let wake = DispatchWorkItem { [weak self] in
                guard let self, !self.isPausedByInteraction else { return }
                let finishCb = self.oneShotCompletion
                self.oneShotFinishWork?.cancel()
                self.oneShotFinishWork = nil
                self.oneShotCompletion = nil
                self.beginExitSequence(reduceMotion: reduceMotion) {
                    finishCb?()
                }
            }
            holdWakeWork = wake
            DispatchQueue.main.asyncAfter(deadline: .now() + exitAfter, execute: wake)
        }
    }

    public func beginExitSequence(reduceMotion: Bool, completion: @escaping () -> Void) {
        if case .finished = phase {
            completion()
            return
        }
        holdWakeWork?.cancel()
        holdWakeWork = nil
        oneShotFinishWork?.cancel()
        oneShotFinishWork = nil
        oneShotCompletion = nil
        resumeAutoHideWork?.cancel()
        resumeAutoHideWork = nil
        exitTimeoutWork?.cancel()
        exitCompletion = completion
        lastReduceMotion = reduceMotion
        isPausedByInteraction = false
        phase = .exiting(startedAt: Date())

        let duration = Self.endingDuration(for: onScreenDuration, reduceMotion: reduceMotion) + 0.05
        let work = DispatchWorkItem { [weak self] in
            self?.finishExitIfNeeded()
        }
        exitTimeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    public func pauseForExpansion() {
        isPausedByInteraction = true
        holdWakeWork?.cancel()
        holdWakeWork = nil
        oneShotFinishWork?.cancel()
        oneShotFinishWork = nil
        oneShotCompletion = nil
        resumeAutoHideWork?.cancel()
        resumeAutoHideWork = nil
        exitTimeoutWork?.cancel()
        exitTimeoutWork = nil
        exitCompletion = nil
    }

    public func resumeParkedState() {
        isPausedByInteraction = false
        phase = .parked
    }

    public func resumeFromExpansionAndAutoHide(reduceMotion: Bool, completion: @escaping () -> Void) {
        pauseForExpansion()
        isPausedByInteraction = false
        phase = .parked
        let work = DispatchWorkItem { [weak self] in
            self?.beginExitSequence(reduceMotion: reduceMotion, completion: completion)
        }
        let pauseDelay: TimeInterval = onScreenDuration < PostureRiseOrbKinematics.totalDuration ? 0.20 : 0.45
        resumeAutoHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + pauseDelay, execute: work)
    }

    public func stopAll() {
        holdWakeWork?.cancel()
        holdWakeWork = nil
        oneShotFinishWork?.cancel()
        oneShotFinishWork = nil
        oneShotCompletion = nil
        resumeAutoHideWork?.cancel()
        resumeAutoHideWork = nil
        exitTimeoutWork?.cancel()
        exitTimeoutWork = nil
        exitCompletion = nil
        phase = .finished
    }

    public func clockTime(at now: Date, continuousOneShot: Bool? = nil, allowHaptics: Bool = true) -> TimeInterval {
        let effectiveOneShot = continuousOneShot ?? isContinuousOneShot
        switch phase {
        case .entering(let startedAt):
            let realElapsed = max(0, now.timeIntervalSince(startedAt))
            let needsExtendedHold = effectiveOneShot && (onScreenDuration > PostureRiseOrbKinematics.totalDuration + 0.05)

            let elapsed: TimeInterval
            if !effectiveOneShot || needsExtendedHold {
                elapsed = realElapsed
            } else {
                // Map `1s`, `2s`, or `3s` across intro/action [0..2.20s] and preserve a clearly visible [2.20..3.00s] ending
                let exitWindow = Self.endingDuration(for: onScreenDuration, reduceMotion: lastReduceMotion)
                let introWindow = max(0.35, onScreenDuration - exitWindow)
                if realElapsed < introWindow {
                    elapsed = (realElapsed / introWindow) * PostureRiseOrbKinematics.exitStartTime
                } else {
                    let exitSpan = PostureRiseOrbKinematics.totalDuration - PostureRiseOrbKinematics.exitStartTime
                    let exitProgress = (realElapsed - introWindow) / max(0.14, exitWindow)
                    elapsed = PostureRiseOrbKinematics.exitStartTime + exitProgress * exitSpan
                }
            }

            if allowHaptics && !lastReduceMotion && !hasFiredPopHaptic && elapsed >= PostureRiseOrbKinematics.hapticPopTime {
                hasFiredPopHaptic = true
                DispatchQueue.main.async {
                    HapticFeedbackService.shared.orbPopTick()
                }
            }
            if (!effectiveOneShot || needsExtendedHold) && elapsed >= PostureRiseOrbKinematics.parkHoldTime {
                DispatchQueue.main.async { [weak self] in
                    if case .entering = self?.phase {
                        self?.phase = .parked
                    }
                }
                return PostureRiseOrbKinematics.parkHoldTime
            }
            if effectiveOneShot && !needsExtendedHold && elapsed >= PostureRiseOrbKinematics.totalDuration {
                DispatchQueue.main.async { [weak self] in
                    self?.finishOneShotIfNeeded()
                }
                return PostureRiseOrbKinematics.totalDuration
            }
            return elapsed

        case .parked:
            return PostureRiseOrbKinematics.parkHoldTime

        case .exiting(let startedAt):
            let realElapsed = max(0, now.timeIntervalSince(startedAt))
            let exitWindow = max(0.14, Self.endingDuration(for: onScreenDuration, reduceMotion: lastReduceMotion))
            let base = lastReduceMotion ? 2.82 : PostureRiseOrbKinematics.exitStartTime
            let progress = realElapsed / exitWindow
            let t = min(PostureRiseOrbKinematics.totalDuration, base + progress * (PostureRiseOrbKinematics.totalDuration - base))
            if t >= PostureRiseOrbKinematics.totalDuration {
                DispatchQueue.main.async { [weak self] in
                    self?.finishExitIfNeeded()
                }
            }
            return t

        case .finished:
            return PostureRiseOrbKinematics.totalDuration
        }
    }

    private func finishOneShotIfNeeded() {
        oneShotFinishWork?.cancel()
        oneShotFinishWork = nil
        guard phase != .finished, !isPausedByInteraction else { return }
        phase = .finished
        let cb = oneShotCompletion
        oneShotCompletion = nil
        cb?()
    }

    private func finishExitIfNeeded() {
        exitTimeoutWork?.cancel()
        exitTimeoutWork = nil
        guard phase != .finished else { return }
        phase = .finished
        let cb = exitCompletion
        exitCompletion = nil
        cb?()
    }
}

// MARK: - Live Posture Rise & Meaning-Matched Glass Orb View
public struct PostureRiseOrbView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var envReduceMotion
    @Environment(\.accessibilityReduceTransparency) private var envReduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared

    let item: WellnessReminderItem
    let orbDiameter: CGFloat
    let travelDistance: CGFloat
    let preset: OrbColorPreset
    let colorTheme: IrisColorTheme
    let fixedTime: TimeInterval?
    let triggerHaptics: Bool
    let isExternalExpanded: Bool
    @ObservedObject var clock: PostureRiseOrbClockController
    let onClickExpand: () -> Void

    public init(
        item: WellnessReminderItem,
        orbDiameter: CGFloat = PostureRiseOrbKinematics.settledOrbDiameter,
        travelDistance: CGFloat = PostureRiseOrbKinematics.preferredLiveTravelDistance,
        preset: OrbColorPreset? = nil,
        colorTheme: IrisColorTheme? = nil,
        fixedTime: TimeInterval? = nil,
        triggerHaptics: Bool = true,
        isExternalExpanded: Bool = false,
        clock: PostureRiseOrbClockController,
        onClickExpand: @escaping () -> Void = {}
    ) {
        self.item = item
        self.orbDiameter = orbDiameter
        self.travelDistance = travelDistance
        self.preset = preset ?? AppSettings.shared.orbColorPreset
        self.colorTheme = colorTheme ?? AppSettings.shared.colorTheme
        self.fixedTime = fixedTime
        self.triggerHaptics = triggerHaptics
        self.isExternalExpanded = isExternalExpanded
        self.clock = clock
        self.onClickExpand = onClickExpand
    }

    private var reduceMotion: Bool {
        envReduceMotion
    }

    private var reduceTransparency: Bool {
        envReduceTransparency || glassManager.systemReduceTransparency
    }

    private var increaseContrast: Bool {
        (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
    }

    private var activeTravel: CGFloat {
        reduceMotion || RoseOrbMotion.travelFraction(item.kind) == 0 ? 0 : travelDistance
    }

    private var frameHeight: CGFloat {
        orbDiameter * 1.44 + activeTravel
    }

    private var frameWidth: CGFloat {
        max(IrisDesign.Reminder.minimumOrbWidth, orbDiameter * 1.92)
    }

    public var body: some View {
        Group {
            if let fixedT = fixedTime {
                renderFrame(t: fixedT)
            } else {
                let runTimeline = !isExternalExpanded && clock.isTimelineActive
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !runTimeline)) { timeline in
                    let t = clock.clockTime(at: timeline.date, allowHaptics: triggerHaptics)
                    renderFrame(t: t)
                }
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .onDisappear {
            if fixedTime == nil {
                clock.stopAll()
            }
        }
    }

    @ViewBuilder
    private func renderFrame(t: TimeInterval) -> some View {
        let state = PostureRiseOrbKinematics.state(at: t, kind: item.kind, reduceMotion: reduceMotion)
        let motion = RoseOrbMotion(kind: item.kind, state: state, diameter: orbDiameter,
                                   travel: activeTravel, reduced: reduceMotion)
        let hitHeight = max(IrisDesign.Reminder.minimumHit, motion.height)
        let hitWidth = max(IrisDesign.Reminder.minimumHit, motion.width)
        let bodyCenterY = motion.bodyY
        let ink = reduceTransparency && scheme == .light ? IrisDesign.Reminder.smokedInk : IrisDesign.Reminder.mask

        ZStack {
            if state.discOpacity > 0.004 && motion.width > 1 && motion.height > 1 {
                darkGlassBody(width: motion.width, height: motion.height)
                    .overlay {
                        if !reduceTransparency && !increaseContrast {
                            illumination(motion)
                        }
                    }
                    .opacity(state.discOpacity)
                    .position(x: frameWidth * 0.5, y: bodyCenterY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if !reduceMotion {
                ripples(t: t, motion: motion, ink: ink)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if state.orbOpacity > 0.004 && state.orbScale > 0.01 {
                iconView(state: state, motion: motion, ink: ink)
                    .scaleEffect(state.orbScale)
                    .opacity(state.orbOpacity)
                    .position(x: frameWidth * 0.5, y: motion.iconY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            // 3. Localized click target on the orb/capsule only (keeps rest of panel pass-through; no hover-to-expand)
            if fixedTime == nil && !isExternalExpanded && state.discOpacity > 0.05 {
                Button(action: onClickExpand) {
                    Capsule(style: .continuous)
                        .fill(IrisDesign.clear)
                        .frame(width: hitWidth, height: hitHeight)
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .position(x: frameWidth * 0.5, y: bodyCenterY)
                .accessibilityLabel(WellnessPopupCategorySpec.forKind(item.kind).categoryLabel)
                .accessibilityValue(item.title)
                .accessibilityHint("Click to expand reminder actions")
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .accessibilityElement(children: fixedTime == nil ? .contain : .ignore)
    }

    @ViewBuilder
    private func darkGlassBody(width: CGFloat, height: CGFloat) -> some View {
        let lens = GlassPillPalette.resolve(preset: preset, colorTheme: colorTheme, kind: item.kind,
                                            colorScheme: scheme, reduceTransparency: reduceTransparency,
                                            increaseContrast: increaseContrast)
        Capsule()
            .fill(reduceTransparency ? IrisDesign.clear : IrisDesign.Reminder.roseWash)
            .frame(width: width, height: height)
            .modifier(IrisDesign.ReminderGlass(shape: Capsule(), palette: lens,
                                               native: IrisDesign.Reminder.supportsGlass(opaque: reduceTransparency),
                                               opaque: reduceTransparency, contrast: increaseContrast,
                                               reduceMotion: reduceMotion, rimOpacity: 0.72))
    }

    private func illumination(_ motion: RoseOrbMotion) -> some View {
        let light = preset == .reference ? IrisDesign.Reminder.roseWarm : IrisDesign.Reminder.roseLight
        let strength = 0.44 + 0.12 * motion.emphasis
        return Capsule()
            .fill(RadialGradient(colors: [light.opacity(strength), light.opacity(strength * 0.42), IrisDesign.clear],
                                 center: UnitPoint(x: 0.5, y: (motion.height - motion.tail) / (2 * motion.height)),
                                 startRadius: 0, endRadius: orbDiameter * 0.59))
    }

    @ViewBuilder
    private func ripples(t: TimeInterval, motion: RoseOrbMotion, ink: Color) -> some View {
        let edge = reduceTransparency || increaseContrast ? ink : IrisDesign.Reminder.rose
        if item.kind == "water" {
            ForEach(0..<2, id: \.self) { index in
                let u = RoseOrbMotion.ripple(at: t, index: index)
                if u > 0 && u < 1 {
                    let span = orbDiameter * (0.87 + 0.94 * (1 - pow(1 - u, 3)))
                    Ellipse()
                        .stroke(edge, lineWidth: IrisDesign.Reminder.hairline)
                        .frame(width: span, height: span * 0.22)
                        .opacity(min(1, u * 9) * (1 - u) * 0.94)
                        .position(x: frameWidth / 2, y: orbDiameter * (1.21 + u * 0.06) + activeTravel)
                }
            }
        } else if item.kind == "breath" && motion.emphasis > 0 {
            let span = orbDiameter * (1.19 + 0.47 * motion.emphasis)
            Circle()
                .stroke(edge, lineWidth: IrisDesign.Reminder.hairline)
                .frame(width: span, height: span)
                .opacity(0.44 * motion.emphasis)
                .position(x: frameWidth / 2, y: motion.iconY)
        }
    }

    @ViewBuilder
    private func iconView(state: PostureRiseOrbState, motion: RoseOrbMotion, ink: Color) -> some View {
        let iconBoxSide = orbDiameter * 0.54
        let strokeWidth = max(IrisDesign.Reminder.minStroke, orbDiameter * 0.10)

        switch item.kind {
        case "posture":
            MorphablePostureArrowShape(morphProgress: state.iconMorphProgress)
                .stroke(
                    ink,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                )
                .frame(width: iconBoxSide, height: iconBoxSide)

        case "blink":
            BlinkOrbIconView(
                eyeState: state.blinkState,
                orbDiameter: orbDiameter,
                inkColor: ink,
                reduceMotion: reduceMotion
            )

        case "water":
            Image(systemName: "drop.fill")
                .font(.system(size: orbDiameter * 0.49, weight: .medium))
                .foregroundStyle(ink)
                .scaleEffect(x: 1 + 0.08 * motion.impact, y: 1 - 0.14 * motion.impact)

        case "breath":
            let ring = orbDiameter * (0.39 + 0.25 * motion.emphasis)
            let core = orbDiameter * (0.21 + 0.06 * motion.emphasis)
            ZStack {
                Circle()
                    .stroke(ink.opacity(increaseContrast ? 1 : 0.53 + 0.2 * motion.emphasis),
                            lineWidth: max(IrisDesign.Reminder.minStroke, orbDiameter * 0.065))
                    .frame(width: ring, height: ring)
                Circle().fill(ink).frame(width: core, height: core)
            }

        case "stretch":
            RoseReach(reach: motion.reach, lift: motion.lift)
                .stroke(ink, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round))
                .frame(width: orbDiameter, height: orbDiameter)

        default:
            Image(systemName: WellnessPopupCategorySpec.forKind(item.kind).actionSymbol)
                .font(.system(size: orbDiameter * 0.48, weight: .bold))
                .foregroundColor(ink)
        }
    }
}

private struct RoseReach: Shape {
    let reach: CGFloat
    let lift: CGFloat

    func path(in rect: CGRect) -> Path {
        let d = rect.width
        let shoulder = CGPoint(x: rect.midX, y: rect.midY - d * 0.036 * lift)
        let angle = 0.91 * (1 - reach) * (1 - lift) - 1.04 * lift
        let length = d * (0.21 + 0.12 * reach - 0.07 * lift)
        var path = Path()
        let head = CGPoint(x: shoulder.x, y: shoulder.y - d * 0.16)
        path.move(to: head)
        path.addLine(to: CGPoint(x: head.x, y: head.y + d * 0.013))
        path.move(to: shoulder)
        path.addLine(to: CGPoint(x: rect.midX, y: rect.midY + d * 0.22))
        let span = d * 0.05 + length * cos(angle)
        for sign: CGFloat in [-1, 1] {
            path.move(to: shoulder)
            path.addLine(to: CGPoint(x: shoulder.x + sign * span, y: shoulder.y + length * sin(angle)))
        }
        return path
    }
}

// MARK: - Storyboard Scrubber & Fixed Timestamp Previews
#if DEBUG
private final class PostureOrbPreviewScrubberState: ObservableObject {
    @Published var scrubbedTime: Double = 1.20
    @Published var isPlaying: Bool = false
    @Published var preset: OrbColorPreset = .reference
    @Published var kind: String = "posture"
    @Published var colorTheme: IrisColorTheme = .biophilicSage

    private var timer: Timer?

    deinit {
        timer?.invalidate()
    }

    func togglePlay() {
        isPlaying.toggle()
        if isPlaying {
            if scrubbedTime >= 3.05 { scrubbedTime = 0.0 }
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                guard let self else { return }
                let next = self.scrubbedTime + (1.0 / 60.0)
                if next >= 3.10 {
                    self.scrubbedTime = 0.0
                } else {
                    self.scrubbedTime = next
                }
            }
        } else {
            timer?.invalidate()
            timer = nil
        }
    }

    func stop() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }
}

private struct PostureRiseOrbScrubberPreviewCanvas: View {
    @StateObject private var preview = PostureOrbPreviewScrubberState()
    @StateObject private var clock = PostureRiseOrbClockController()

    private static let postureTimestamps: [Double] = [0.50, 0.67, 1.00, 1.17, 1.20, 1.40, 2.00, 2.40]
    private static let blinkTimestamps: [Double] = [0.50, 0.70, 0.90, 1.10, 1.20, 1.40, 2.00]

    private var activeTimestamps: [Double] {
        preview.kind == "blink" ? Self.blinkTimestamps : Self.postureTimestamps
    }

    @ViewBuilder
    private var sceneBackdrop: some View {
        if preview.kind == "blink" {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.sRGB, red: 0.24, green: 0.08, blue: 0.56, opacity: 1.0),
                        Color(.sRGB, red: 0.48, green: 0.14, blue: 0.68, opacity: 1.0),
                        Color(.sRGB, red: 0.16, green: 0.06, blue: 0.36, opacity: 1.0)
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
                Ellipse()
                    .fill(Color(.sRGB, red: 0.55, green: 0.18, blue: 0.78, opacity: 0.34))
                    .frame(width: 420, height: 260)
                    .rotationEffect(.degrees(-22))
                    .offset(x: 40, y: -40)
            }
        } else {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(.sRGB, red: 0.46, green: 0.06, blue: 0.10, opacity: 1.0),
                        Color(.sRGB, red: 0.86, green: 0.18, blue: 0.05, opacity: 1.0),
                        Color(.sRGB, red: 0.60, green: 0.12, blue: 0.16, opacity: 1.0)
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
                Ellipse()
                    .fill(Color(.sRGB, red: 0.94, green: 0.25, blue: 0.18, opacity: 0.35))
                    .frame(width: 420, height: 260)
                    .rotationEffect(.degrees(-22))
                    .offset(x: 40, y: -40)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Picker("Preset", selection: $preview.preset) {
                    ForEach(OrbColorPreset.allCases) { p in
                        Text(p.title).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 220)

                Picker("Kind", selection: $preview.kind) {
                    Text("Posture").tag("posture")
                    Text("Blink").tag("blink")
                    Text("Water").tag("water")
                    Text("Breath").tag("breath")
                    Text("Stretch").tag("stretch")
                }
                .pickerStyle(.segmented)
                .frame(width: 340)

                Spacer()

                Button(preview.isPlaying ? "Pause" : "Play Loop") {
                    preview.togglePlay()
                }
            }

            HStack(spacing: 16) {
                VStack(spacing: 8) {
                    ZStack {
                        sceneBackdrop
                        PostureRiseOrbView(
                            item: WellnessReminderItem(title: "Signature Orb", icon: "figure.walk", kind: preview.kind),
                            orbDiameter: 48,
                            travelDistance: 120,
                            preset: preview.preset,
                            colorTheme: preview.colorTheme,
                            fixedTime: preview.scrubbedTime,
                            triggerHaptics: false,
                            clock: clock
                        )
                    }
                    .frame(width: 128, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.18), lineWidth: 1))

                    Text(String(format: "t = %.2fs", preview.scrubbedTime))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Time Scrubber (0.00s – 3.10s)")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        let st = PostureRiseOrbKinematics.state(at: preview.scrubbedTime, kind: preview.kind)
                        if preview.kind == "blink" {
                            Text(String(format: "disc:%.2f orb:%.2f open:%.2f arc:%.2f sqY:%.2f", st.discScale, st.orbScale, st.blinkState.openness, st.blinkState.arcBlend, st.blinkState.squashScaleY))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(.secondary)
                        } else {
                            Text(String(format: "disc:%.2f orb:%.2f y:%.2f cap:%.2f p:%.2f", st.discScale, st.orbScale, st.orbYNormalized, st.capsuleLengthFactor, st.iconMorphProgress))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }

                    Slider(value: $preview.scrubbedTime, in: 0.0...3.10, step: 0.01)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(activeTimestamps, id: \.self) { ts in
                                Button(action: {
                                    preview.stop()
                                    preview.scrubbedTime = ts
                                }) {
                                    VStack(spacing: 4) {
                                        ZStack {
                                            sceneBackdrop
                                            PostureRiseOrbView(
                                                item: WellnessReminderItem(title: "Preview", icon: "eye.fill", kind: preview.kind),
                                                orbDiameter: 38,
                                                travelDistance: 74,
                                                preset: preview.preset,
                                                colorTheme: preview.colorTheme,
                                                fixedTime: ts,
                                                triggerHaptics: false,
                                                clock: clock
                                            )
                                        }
                                        .frame(width: 72, height: 138)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(abs(preview.scrubbedTime - ts) < 0.015 ? Color.white : Color.white.opacity(0.14), lineWidth: abs(preview.scrubbedTime - ts) < 0.015 ? 2 : 0.75)
                                        )

                                        Text(String(format: "t=%.2fs", ts))
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 780)
        .onDisappear {
            preview.stop()
        }
    }
}

struct PostureRiseOrb_Previews: PreviewProvider {
    private static let postureSnapshots: [Double] = [0.50, 0.67, 1.00, 1.17, 1.20, 1.40, 2.00, 2.40]
    private static let blinkSnapshots: [Double] = [0.50, 0.70, 0.90, 1.10, 1.20, 1.40, 2.00]

    private static func snapshotStrip(kind: String, timestamps: [Double], preset: OrbColorPreset, title: String) -> some View {
        let isBlink = (kind == "blink")
        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
            HStack(spacing: 8) {
                ForEach(timestamps, id: \.self) { ts in
                    VStack(spacing: 4) {
                        ZStack {
                            LinearGradient(
                                colors: isBlink
                                    ? [
                                        Color(.sRGB, red: 0.24, green: 0.08, blue: 0.56, opacity: 1.0),
                                        Color(.sRGB, red: 0.48, green: 0.14, blue: 0.68, opacity: 1.0)
                                    ]
                                    : [
                                        Color(.sRGB, red: 0.46, green: 0.06, blue: 0.10, opacity: 1.0),
                                        Color(.sRGB, red: 0.86, green: 0.18, blue: 0.05, opacity: 1.0)
                                    ],
                                startPoint: .topTrailing,
                                endPoint: .bottomLeading
                            )
                            PostureRiseOrbView(
                                item: WellnessReminderItem(
                                    title: isBlink ? "Blink your eyes gently" : "Drop shoulders & sit tall",
                                    icon: isBlink ? "eye.fill" : "figure.walk",
                                    kind: kind
                                ),
                                orbDiameter: 44,
                                travelDistance: isBlink ? 0 : 78,
                                preset: preset,
                                colorTheme: .biophilicSage,
                                fixedTime: ts,
                                triggerHaptics: false,
                                clock: PostureRiseOrbClockController()
                            )
                        }
                        .frame(width: 78, height: isBlink ? 96 : 148)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text(String(format: "t=%.2fs", ts))
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
        }
        .padding(14)
    }

    static var previews: some View {
        Group {
            PostureRiseOrbScrubberPreviewCanvas()
                .previewDisplayName("Signature Orb Interactive Time Scrubber")

            snapshotStrip(kind: "blink", timestamps: blinkSnapshots, preset: .reference, title: "Blink Reference Snapshots (0.50 – 2.00s)")
                .previewDisplayName("Blink Snapshots · Reference Palette")

            snapshotStrip(kind: "blink", timestamps: blinkSnapshots, preset: .irisTheme, title: "Blink Iris Theme Snapshots (0.50 – 2.00s)")
                .previewDisplayName("Blink Snapshots · Iris Theme")

            snapshotStrip(kind: "posture", timestamps: postureSnapshots, preset: .reference, title: "Posture Reference Snapshots (0.50 – 2.40s)")
                .previewDisplayName("Posture Snapshots · Reference Palette")

            snapshotStrip(kind: "posture", timestamps: postureSnapshots, preset: .irisTheme, title: "Posture Iris Theme Snapshots (0.50 – 2.40s)")
                .previewDisplayName("Posture Snapshots · Iris Theme")
        }
    }
}
#endif
