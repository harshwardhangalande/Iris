import AppKit
import SwiftUI

// MARK: - macOS 13-25 Liquid Bridge Shape During Pill -> Button Droplet Split
struct PillDropletBridgeShape: Shape {
    var progress: CGFloat // 0 = joined, 1 = detached

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Neck pinches and vanishes cleanly as separation exceeds ~65%
        let pinch = max(0, 1.0 - progress * 1.45)
        guard pinch > 0.02, rect.width > 1, rect.height > 1 else { return path }

        let midY = rect.midY
        let halfEdgeHeight = (rect.height * 0.34) * pinch
        let waistHalfHeight = (rect.height * 0.14) * pinch * pinch

        path.move(to: CGPoint(x: rect.minX, y: midY - halfEdgeHeight))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY - halfEdgeHeight),
            control: CGPoint(x: rect.midX, y: midY - waistHalfHeight)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: midY + halfEdgeHeight))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: midY + halfEdgeHeight),
            control: CGPoint(x: rect.midX, y: midY + waistHalfHeight)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Smoky Dark Liquid Glass Tokens & Surface Decorations
struct GlassPillStyleTokens {
    static let darkSmokyTint = RGBAColorSpec(0.14, 0.155, 0.195, 0.82)
    static let darkSolidFallback = Color(.sRGB, red: 0.14, green: 0.155, blue: 0.195, opacity: 1.0)
    static let warmRoseGlow = Color(.sRGB, red: 0.94, green: 0.40, blue: 0.56, opacity: 0.25)
    static let lightSolidFallback = Color(nsColor: .windowBackgroundColor)

    static func foregroundInk(colorScheme: ColorScheme, reduceTransparency: Bool, increaseContrast: Bool) -> Color {
        if reduceTransparency && colorScheme == .light {
            return increaseContrast ? Color.black : Color(.sRGB, red: 0.08, green: 0.10, blue: 0.14, opacity: 1.0)
        }
        return Color.white
    }

    static func pillBorderColor(colorScheme: ColorScheme, reduceTransparency: Bool, increaseContrast: Bool) -> Color {
        if increaseContrast {
            return (reduceTransparency && colorScheme == .light)
                ? Color.black.opacity(0.60)
                : Color.white.opacity(0.62)
        }
        if reduceTransparency && colorScheme == .light {
            return Color.black.opacity(0.18)
        }
        return Color.white.opacity(colorScheme == .light ? 0.26 : 0.18)
    }

    static func rainbowStreakGradient(phase: Double) -> LinearGradient {
        let shift = CGFloat(phase) * 0.35
        return LinearGradient(
            colors: [
                Color.clear,
                Color(.sRGB, red: 0.96, green: 0.44, blue: 0.56, opacity: 0.58),
                Color(.sRGB, red: 0.98, green: 0.78, blue: 0.34, opacity: 0.52),
                Color(.sRGB, red: 0.35, green: 0.85, blue: 0.82, opacity: 0.58),
                Color(.sRGB, red: 0.54, green: 0.46, blue: 0.98, opacity: 0.58),
                Color.clear
            ],
            startPoint: UnitPoint(x: -0.25 + shift, y: 0.5),
            endPoint: UnitPoint(x: 1.05 + shift, y: 0.5)
        )
    }
}

// MARK: - ViewModel Owning Lifecycle, Hold-to-Confirm & Droplet Split State
final class LiquidGlassPillViewModel: ObservableObject {
    @Published var isAppeared: Bool = false
    @Published var showSplitButton: Bool = false
    @Published var textRevealProgress: CGFloat = 0.0
    @Published var isCollapsedToDroplet: Bool = false
    @Published var holdProgress: Double = 0.0
    @Published var isHoldingConfirm: Bool = false
    @Published var isConfirmPressed: Bool = false
    @Published var isHovered: Bool = false
    @Published var hoverPointerNormalized: CGSize = .zero
    @Published var isStackTransitioning: Bool = false
    @Published var ripplePhases: [Bool] = [false, false, false]

    private var scheduledWork: [DispatchWorkItem] = []
    private var holdTimer: Timer?
    private let holdDuration: TimeInterval = 1.05

    deinit {
        cancelAll()
    }

    func startLifecycle(reduceMotion: Bool, startCollapsed: Bool, quickSplit: Bool = false, shortDuration: Bool = false) {
        cancelAll()
        isCollapsedToDroplet = startCollapsed
        isHoldingConfirm = false
        isConfirmPressed = false
        holdProgress = 0.0
        ripplePhases = [false, false, false]

        if reduceMotion {
            isAppeared = true
            showSplitButton = !startCollapsed
            textRevealProgress = startCollapsed ? 0.0 : 1.0
            return
        }

        if quickSplit && !startCollapsed {
            isAppeared = true
            showSplitButton = false
            textRevealProgress = 0.0
            triggerExpandedReveal(delaySplit: 0.10)
            return
        }

        isAppeared = false
        showSplitButton = false
        textRevealProgress = 0.0

        // 1. Edge-rise appear spring
        DispatchQueue.main.async { [weak self] in
            withAnimation(.spring(response: 0.46, dampingFraction: 0.78)) {
                self?.isAppeared = true
            }
        }

        // 2. Staggered 3 faint expanding ripple rings on appear
        for index in 0..<3 {
            let rippleWork = DispatchWorkItem { [weak self] in
                guard let self else { return }
                withAnimation(.easeOut(duration: 0.48)) {
                    self.ripplePhases[index] = true
                }
            }
            scheduledWork.append(rippleWork)
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.09, execute: rippleWork)
        }

        if !startCollapsed {
            triggerExpandedReveal(delaySplit: shortDuration ? 0.14 : 0.48)
        }
    }

    func expandFromOrb(reduceMotion: Bool) {
        guard isCollapsedToDroplet else { return }
        if reduceMotion {
            isCollapsedToDroplet = false
            showSplitButton = true
            textRevealProgress = 1.0
            return
        }
        withAnimation(.spring(response: 0.40, dampingFraction: 0.76)) {
            isCollapsedToDroplet = false
        }
        triggerExpandedReveal(delaySplit: 0.14)
    }

    func collapseToDroplet(reduceMotion: Bool) {
        guard !isCollapsedToDroplet, !isHovered, !isHoldingConfirm else { return }
        if reduceMotion {
            // Reduce Motion avoids morphing shapes; stays cleanly expanded until crossfade dismiss.
            return
        }
        withAnimation(.easeOut(duration: 0.18)) {
            textRevealProgress = 0.0
        }
        withAnimation(.spring(response: 0.46, dampingFraction: 0.80)) {
            showSplitButton = false
            isCollapsedToDroplet = true
        }
    }

    func animateStackAdvance(reduceMotion: Bool, commitPop: @escaping () -> Void) {
        if reduceMotion {
            isStackTransitioning = true
            commitPop()
            withAnimation(.easeOut(duration: 0.15)) {
                isStackTransitioning = false
            }
            return
        }
        withAnimation(.easeOut(duration: 0.16)) {
            isStackTransitioning = true
            textRevealProgress = 0.0
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            commitPop()
            self.isStackTransitioning = false
            withAnimation(.easeOut(duration: 0.28)) {
                self.textRevealProgress = 1.0
            }
        }
        scheduledWork.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: work)
    }

    func beginHold(reduceMotion: Bool, onComplete: @escaping () -> Void) {
        guard !isHoldingConfirm else { return }
        isHoldingConfirm = true
        holdProgress = 0.02
        holdTimer?.invalidate()
        HapticFeedbackService.shared.buttonTap()

        let tickInterval = 0.02
        holdTimer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            let next = min(1.0, self.holdProgress + (tickInterval / self.holdDuration))
            self.holdProgress = next
            if next >= 1.0 {
                timer.invalidate()
                self.holdTimer = nil
                self.isHoldingConfirm = false
                self.holdProgress = 0.0
                onComplete()
            }
        }
    }

    func cancelHold(reduceMotion: Bool) {
        holdTimer?.invalidate()
        holdTimer = nil
        isHoldingConfirm = false
        withAnimation(reduceMotion ? .easeOut(duration: 0.1) : .spring(response: 0.22, dampingFraction: 0.78)) {
            holdProgress = 0.0
        }
    }

    func cancelAll() {
        holdTimer?.invalidate()
        holdTimer = nil
        scheduledWork.forEach { $0.cancel() }
        scheduledWork.removeAll()
    }

    private func triggerExpandedReveal(delaySplit: TimeInterval) {
        let revealWork = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.42)) {
                self?.textRevealProgress = 1.0
            }
        }
        scheduledWork.append(revealWork)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10, execute: revealWork)

        let splitWork = DispatchWorkItem { [weak self] in
            withAnimation(.spring(response: 0.44, dampingFraction: 0.72)) {
                self?.showSplitButton = true
            }
        }
        scheduledWork.append(splitWork)
        DispatchQueue.main.asyncAfter(deadline: .now() + delaySplit, execute: splitWork)
    }
}

// MARK: - Iris-Inspired Liquid Glass Pill (Interactive Split, Edge Rise & Timed Collapse)
public struct LiquidGlassPillView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var envReduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Namespace private var glassMorphNamespace

    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @StateObject private var vm = LiquidGlassPillViewModel()

    let items: [WellnessReminderItem]
    let batchTotal: Int
    let holdToConfirm: Bool
    let startsCollapsedAsOrb: Bool
    let metrics: WellnessPopupMetrics
    let onScreenDuration: TimeInterval
    let countdownProgress: Double
    let isPreview: Bool
    let entranceEdgeOffset: CGSize
    let onHoverChanged: (Bool) -> Void
    let onConfirmCurrent: (WellnessReminderItem) -> Void
    let onDismissAll: () -> Void

    public init(
        items: [WellnessReminderItem],
        batchTotal: Int = 1,
        holdToConfirm: Bool,
        startsCollapsedAsOrb: Bool = false,
        popupSize: WellnessPopupSize = .medium,
        popupScale: Double? = nil,
        onScreenDuration: TimeInterval = WellnessPopupMetrics.defaultDuration,
        countdownProgress: Double = 1.0,
        isPreview: Bool = false,
        entranceEdgeOffset: CGSize = CGSize(width: 0, height: -34),
        onHoverChanged: @escaping (Bool) -> Void = { _ in },
        onConfirmCurrent: @escaping (WellnessReminderItem) -> Void,
        onDismissAll: @escaping () -> Void = {}
    ) {
        self.items = items
        self.batchTotal = max(1, batchTotal)
        self.holdToConfirm = holdToConfirm
        self.startsCollapsedAsOrb = startsCollapsedAsOrb
        self.metrics = WellnessPopupMetrics(scale: popupScale ?? Double(popupSize.scaleFactor))
        self.onScreenDuration = max(WellnessPopupMetrics.minDuration, onScreenDuration)
        self.countdownProgress = countdownProgress
        self.isPreview = isPreview
        self.entranceEdgeOffset = entranceEdgeOffset
        self.onHoverChanged = onHoverChanged
        self.onConfirmCurrent = onConfirmCurrent
        self.onDismissAll = onDismissAll
    }

    private var reduceTransparency: Bool {
        envReduceTransparency || glassManager.systemReduceTransparency
    }

    private var increaseContrast: Bool {
        (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
    }

    private var frontItem: WellnessReminderItem {
        items.first ?? WellnessReminderItem(title: "Slow blink ×3 softly", icon: "eye.fill", kind: "blink")
    }

    private var stackCount: Int {
        min(3, items.count)
    }

    public var body: some View {
        let fgInk = GlassPillStyleTokens.foregroundInk(
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        let borderInk = GlassPillStyleTokens.pillBorderColor(
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        let borderWidth: CGFloat = increaseContrast ? 1.5 : 0.75

        let safeTimeoutProgress = startsCollapsedAsOrb ? 1.0 : countdownProgress
        let allowIdleCollapse = onScreenDuration > 2.5
        let shouldAutoCollapse = allowIdleCollapse && !isPreview && !startsCollapsedAsOrb && !vm.isHovered && !vm.isHoldingConfirm && safeTimeoutProgress <= 0.50

        let innerSlideX: CGFloat = min(max(entranceEdgeOffset.width * 0.35, -16), 16)
        let innerSlideY: CGFloat = min(max(entranceEdgeOffset.height * 0.42, -16), 16)

        let startsQuickFromOrb = !startsCollapsedAsOrb && entranceEdgeOffset == .zero
        return ZStack {
            // Faint 2-3 expanding concentric ripple rings during initial appear only
            if !reduceMotion && !startsCollapsedAsOrb && !startsQuickFromOrb {
                ForEach(0..<3, id: \.self) { index in
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(vm.ripplePhases[index] ? 0.0 : 0.26), lineWidth: 1.0)
                        .frame(
                            width: vm.showSplitButton ? (metrics.pillMaxWidth * 0.96) : (metrics.pillMaxWidth * 0.83),
                            height: metrics.pillHeight
                        )
                        .scaleEffect(vm.ripplePhases[index] ? (1.14 + CGFloat(index) * 0.07) : 0.94)
                        .allowsHitTesting(false)
                }
            }

            // Stack Depth Cards Peeking Beneath (automatically shown when 2+ co-due reminders stack)
            if stackCount > 1 && !vm.isCollapsedToDroplet {
                ForEach((1..<stackCount).reversed(), id: \.self) { layer in
                    Capsule(style: .continuous)
                        .fill(Color(.sRGB, red: 0.075, green: 0.085, blue: 0.115, opacity: 0.72))
                        .overlay(Capsule(style: .continuous).strokeBorder(borderInk.opacity(0.65), lineWidth: 0.5))
                        .frame(width: metrics.stackShadowPillWidth, height: metrics.pillHeight)
                        .scaleEffect(1.0 - CGFloat(layer) * 0.045)
                        .offset(y: CGFloat(layer) * 5.5 * metrics.scaleFactor)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .allowsHitTesting(false)
                }
            }

            mainMorphContainer(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth)
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.34, dampingFraction: 0.80), value: items.count)
        .offset(x: vm.isAppeared ? 0 : innerSlideX, y: vm.isAppeared ? 0 : innerSlideY)
        .opacity(vm.isAppeared ? 1.0 : 0.0)
        .onAppear {
            let startsQuickFromOrb = !startsCollapsedAsOrb && entranceEdgeOffset == .zero
            vm.startLifecycle(
                reduceMotion: reduceMotion,
                startCollapsed: startsCollapsedAsOrb,
                quickSplit: startsQuickFromOrb,
                shortDuration: onScreenDuration <= 2.2
            )
        }
        .onDisappear {
            vm.cancelAll()
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let loc):
                let normX = (loc.x - 160.0) / 160.0
                let normY = (loc.y - 32.0) / 32.0
                vm.hoverPointerNormalized = CGSize(width: normX, height: normY)
            case .ended:
                vm.hoverPointerNormalized = .zero
            }
        }
        .onHover { hovering in
            vm.isHovered = hovering
            onHoverChanged(hovering)
            if !hovering && startsCollapsedAsOrb && !vm.isCollapsedToDroplet {
                vm.collapseToDroplet(reduceMotion: reduceMotion)
            }
        }
        .onChange(of: shouldAutoCollapse) { collapseNow in
            if collapseNow {
                vm.collapseToDroplet(reduceMotion: reduceMotion)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Confirm reminder")) {
            performConfirmAction()
        }
        .accessibilityAction(named: Text("Dismiss reminder")) {
            onDismissAll()
        }
    }

    @ViewBuilder
    private func mainMorphContainer(fgInk: Color, borderInk: Color, borderWidth: CGFloat) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: 10) {
                morphContentRow(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth, usesNativeGlass: true)
            }
        } else {
            morphContentRow(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth, usesNativeGlass: false)
        }
    }

    @ViewBuilder
    private func morphContentRow(
        fgInk: Color,
        borderInk: Color,
        borderWidth: CGFloat,
        usesNativeGlass: Bool
    ) -> some View {
        let isDroplet = vm.isCollapsedToDroplet
        let splitGap: CGFloat = (!isDroplet && vm.showSplitButton) ? 10 : 0

        HStack(spacing: splitGap) {
            if isDroplet {
                collapsedDropletView(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth, usesNativeGlass: usesNativeGlass)
            } else {
                expandedPillBody(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth, usesNativeGlass: usesNativeGlass)
                    .overlay(alignment: .trailing) {
                        if !usesNativeGlass && vm.showSplitButton {
                            PillDropletBridgeShape(progress: 1.0)
                                .fill(Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 0.72))
                                .frame(width: 12, height: 22)
                                .offset(x: 11)
                                .allowsHitTesting(false)
                        }
                    }

                if vm.showSplitButton {
                    confirmDropletButton(fgInk: fgInk, borderInk: borderInk, borderWidth: borderWidth, usesNativeGlass: usesNativeGlass)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
        }
    }

    @ViewBuilder
    private func collapsedDropletView(
        fgInk: Color,
        borderInk: Color,
        borderWidth: CGFloat,
        usesNativeGlass: Bool
    ) -> some View {
        let dropDiameter = metrics.orbDiameter
        let dropletCore = Button(action: {
            vm.expandFromOrb(reduceMotion: reduceMotion)
        }) {
            ZStack {
                dropletIconGlyph(fgInk: fgInk, size: dropDiameter * 0.47)
            }
            .frame(width: dropDiameter, height: dropDiameter)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(WellnessPopupCategorySpec.forKind(frontItem.kind).categoryLabel): \(frontItem.title)")
        .accessibilityHint("Click to expand reminder")

        if #available(macOS 26.0, *), usesNativeGlass {
            dropletCore
                .overlay(Circle().strokeBorder(borderInk, lineWidth: borderWidth))
                .glassEffect(.clear.tint(GlassPillStyleTokens.darkSmokyTint.color).interactive(), in: .circle)
                .glassEffectID("glass_pill_main", in: glassMorphNamespace)
                .shadow(color: Color.black.opacity(0.32), radius: 6, x: 0, y: 2.5)
        } else {
            dropletCore
                .background(fallbackGlassBackground(in: Circle(), borderInk: borderInk, borderWidth: borderWidth))
                .shadow(color: Color.black.opacity(0.32), radius: 6, x: 0, y: 2.5)
        }
    }

    @ViewBuilder
    private func expandedPillBody(
        fgInk: Color,
        borderInk: Color,
        borderWidth: CGFloat,
        usesNativeGlass: Bool
    ) -> some View {
        let item = frontItem
        let spec = WellnessPopupCategorySpec.forKind(item.kind)
        let shouldAnimateStreak = !reduceMotion && !vm.isCollapsedToDroplet

        let pillInner = Button(action: {
            if !holdToConfirm {
                performConfirmAction()
            }
        }) {
            HStack(spacing: max(8, 10 * metrics.scaleFactor)) {
                Circle()
                    .fill(Color.white.opacity(reduceTransparency && colorScheme == .light ? 0.12 : 0.11))
                    .frame(width: metrics.pillIconCircleSize, height: metrics.pillIconCircleSize)
                    .overlay(dropletIconGlyph(fgInk: fgInk, size: metrics.pillIconCircleSize * 0.5))

                Text(item.title)
                    .font(.system(size: metrics.headlineFontSize, weight: .semibold, design: .rounded))
                    .foregroundColor(fgInk)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .blur(radius: reduceMotion ? 0 : max(0, (1.0 - vm.textRevealProgress) * 4.5))
                    .offset(x: reduceMotion ? 0 : (1.0 - vm.textRevealProgress) * -5.0)
                    .opacity(Double(max(0.05, vm.textRevealProgress)))
                    .mask(
                        GeometryReader { geo in
                            Rectangle()
                                .frame(width: max(0, geo.size.width * (reduceMotion ? 1.0 : vm.textRevealProgress)))
                        }
                    )

                if items.count > 1 {
                    let currentStep = max(1, batchTotal - items.count + 1)
                    Text("\(currentStep)/\(max(batchTotal, items.count))")
                        .font(.system(size: max(9, 10 * min(1.35, metrics.scaleFactor)), weight: .bold, design: .rounded))
                        .foregroundColor(fgInk.opacity(0.70))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(fgInk.opacity(0.14)))
                }
            }
            .padding(.horizontal, metrics.pillPaddingH)
            .padding(.vertical, metrics.pillPaddingV)
            .frame(maxWidth: metrics.pillMaxWidth)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(spec.categoryLabel): \(item.title)")
        .accessibilityHint(holdToConfirm ? "Hold the confirm button to complete, or swipe right to dismiss" : "Click to confirm, or swipe right to dismiss")

        let decoratedPill = pillInner
            .background(smokyInteriorDecorations(borderInk: borderInk, borderWidth: borderWidth, animateStreak: shouldAnimateStreak))

        if #available(macOS 26.0, *), usesNativeGlass {
            decoratedPill
                .glassEffect(.clear.tint(GlassPillStyleTokens.darkSmokyTint.color).interactive(), in: .capsule)
                .glassEffectID("glass_pill_main", in: glassMorphNamespace)
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.14 : 0.34), radius: 7, x: 0, y: 2.5)
        } else {
            decoratedPill
                .background(fallbackGlassBackground(in: Capsule(style: .continuous), borderInk: borderInk, borderWidth: borderWidth))
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.14 : 0.34), radius: 7, x: 0, y: 2.5)
        }
    }

    @ViewBuilder
    private func smokyInteriorDecorations(borderInk: Color, borderWidth: CGFloat, animateStreak: Bool) -> some View {
        ZStack {
            // Soft warm-rose inner glow near the lower-left corner
            Capsule(style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [GlassPillStyleTokens.warmRoseGlow, .clear],
                        center: UnitPoint(x: 0.15, y: 0.88),
                        startRadius: 2,
                        endRadius: 96
                    )
                )

            // Crisp hairline top inner specular highlight
            Capsule(style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(increaseContrast ? 0.45 : 0.28), Color.white.opacity(0.05), .clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 0.75
                )

            // Slowly drifting lower-edge rainbow streak (strictly stopped when hidden or Reduce Motion)
            if animateStreak {
                TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animateStreak)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    let phase = (sin(t * 0.9) + 1.0) * 0.5
                    Capsule(style: .continuous)
                        .strokeBorder(GlassPillStyleTokens.rainbowStreakGradient(phase: phase), lineWidth: 1.35)
                        .mask(
                            LinearGradient(colors: [.clear, .clear, .white], startPoint: .top, endPoint: .bottom)
                        )
                }
            } else {
                Capsule(style: .continuous)
                    .strokeBorder(GlassPillStyleTokens.rainbowStreakGradient(phase: 0.25), lineWidth: 1.2)
                    .mask(
                        LinearGradient(colors: [.clear, .clear, .white], startPoint: .top, endPoint: .bottom)
                    )
            }

            Capsule(style: .continuous)
                .strokeBorder(borderInk, lineWidth: borderWidth)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func fallbackGlassBackground<S: InsettableShape>(in shape: S, borderInk: Color, borderWidth: CGFloat) -> some View {
        ZStack {
            if !reduceTransparency {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: 22, alpha: 1.0)
                    .clipShape(shape)
                shape.fill(Color(.sRGB, red: 0.14, green: 0.155, blue: 0.195, opacity: increaseContrast ? 0.94 : 0.84))
            } else {
                shape.fill(colorScheme == .light ? GlassPillStyleTokens.lightSolidFallback : GlassPillStyleTokens.darkSolidFallback)
            }
            shape.strokeBorder(borderInk, lineWidth: borderWidth)
        }
    }

    @ViewBuilder
    private func confirmDropletButton(
        fgInk: Color,
        borderInk: Color,
        borderWidth: CGFloat,
        usesNativeGlass: Bool
    ) -> some View {
        let spec = WellnessPopupCategorySpec.forKind(frontItem.kind)
        let ringColor = Color(.sRGB, red: 0.24, green: 0.88, blue: 0.72, opacity: 1.0)

        let btnDiameter = metrics.confirmButtonDiameter
        let ringDiameter = btnDiameter - 6
        let baseBtn = Button(action: {
            if !holdToConfirm {
                performConfirmAction()
            }
        }) {
            ZStack {
                if holdToConfirm {
                    Circle()
                        .stroke(fgInk.opacity(0.18), lineWidth: max(2.0, 2.2 * min(1.4, metrics.scaleFactor)))
                        .frame(width: ringDiameter, height: ringDiameter)
                    Circle()
                        .trim(from: 0, to: CGFloat(vm.holdProgress))
                        .stroke(ringColor, style: StrokeStyle(lineWidth: max(2.2, 2.4 * min(1.4, metrics.scaleFactor)), lineCap: .round))
                        .frame(width: ringDiameter, height: ringDiameter)
                        .rotationEffect(.degrees(-90))
                }

                Image(systemName: "checkmark")
                    .font(.system(size: max(11, min(20, 13 * metrics.scaleFactor)), weight: .bold))
                    .foregroundColor(vm.isHoldingConfirm ? ringColor : fgInk)
            }
            .frame(width: btnDiameter, height: btnDiameter)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .scaleEffect(!reduceMotion && (vm.isConfirmPressed || vm.isHoldingConfirm) ? 0.92 : 1.0)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if holdToConfirm {
                        if !vm.isHoldingConfirm {
                            vm.beginHold(reduceMotion: reduceMotion) {
                                performConfirmAction()
                            }
                        }
                    } else if !vm.isConfirmPressed {
                        vm.isConfirmPressed = true
                    }
                }
                .onEnded { _ in
                    if holdToConfirm {
                        vm.cancelHold(reduceMotion: reduceMotion)
                    } else {
                        vm.isConfirmPressed = false
                    }
                }
        )
        .accessibilityLabel(holdToConfirm ? "Hold to confirm \(spec.categoryLabel.lowercased())" : "Confirm \(spec.actionVerb.lowercased())")
        .accessibilityHint(holdToConfirm ? "Press and hold or activate via VoiceOver to complete" : spec.accessibilityHint)

        let actionHost = Group {
            if holdToConfirm {
                ZStack {
                    baseBtn
                    Button(action: performConfirmAction) {
                        EmptyView()
                    }
                    .labelsHidden()
                    .frame(width: 0, height: 0)
                    .opacity(0)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityHidden(true)
                }
            } else {
                baseBtn
                    .keyboardShortcut(.defaultAction)
            }
        }

        if #available(macOS 26.0, *), usesNativeGlass {
            actionHost
                .overlay(Circle().strokeBorder(borderInk, lineWidth: borderWidth))
                .glassEffect(.clear.tint(GlassPillStyleTokens.darkSmokyTint.color).interactive(), in: .circle)
                .glassEffectID("glass_pill_confirm", in: glassMorphNamespace)
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.14 : 0.34), radius: 6, x: 0, y: 2.5)
        } else {
            actionHost
                .background(fallbackGlassBackground(in: Circle(), borderInk: borderInk, borderWidth: borderWidth))
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.14 : 0.34), radius: 6, x: 0, y: 2.5)
        }
    }

    @ViewBuilder
    private func dropletIconGlyph(fgInk: Color, size: CGFloat) -> some View {
        OrbAnimatedGlyphView(
            kind: frontItem.kind,
            size: size * 1.15,
            tintColor: fgInk,
            isActive: vm.isAppeared,
            isHovered: vm.isHovered,
            hoverPointerNormalized: vm.hoverPointerNormalized
        )
    }

    private func performConfirmAction() {
        let item = frontItem
        if items.count > 1 {
            vm.animateStackAdvance(reduceMotion: reduceMotion) {
                onConfirmCurrent(item)
            }
        } else {
            onConfirmCurrent(item)
        }
    }
}
