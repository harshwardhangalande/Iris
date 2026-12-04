import SwiftUI
import AppKit

public struct WellnessReminderItem: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let title: String
    public let icon: String
    public let kind: String

    public init(title: String, icon: String, kind: String) {
        self.title = title
        self.icon = icon
        self.kind = kind
    }
}

private struct WellnessPanelHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

final class WellnessReminderViewModel: ObservableObject {
    @Published var holdProgress: Double = 0.0
    @Published var isHolding: Bool = false
    @Published var orbScale: CGFloat = 0.0
    @Published var orbOpacity: Double = 0.0
    @Published var isCompletedTriggered: Bool = false

    // Swipe & Lifecycle State
    @Published var contentOpacity: Double = 0.0
    @Published var exitOpacity: Double = 1.0
    @Published var isDismissing: Bool = false
    @Published var swipeDragOffsetX: CGFloat = 0.0
    var isSwipingHorizontally: Bool = false

    // Hover & Orb Expansion State
    @Published var isHovered: Bool = false
    @Published var isGlassOrbExpanded: Bool = false
    var glassOrbCollapseWorkItem: DispatchWorkItem?
    var autoDismissWorkItem: DispatchWorkItem?
    var holdTimer: Timer?

    deinit {
        holdTimer?.invalidate()
        autoDismissWorkItem?.cancel()
        glassOrbCollapseWorkItem?.cancel()
    }

    func cancelAutoDismiss() {
        autoDismissWorkItem?.cancel()
        autoDismissWorkItem = nil
    }

    func triggerCompletionBurst() {
        isCompletedTriggered = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.isCompletedTriggered = false
        }
    }
}

public struct WellnessReminderFloatingView: View {
    public static let horizontalInset: CGFloat = 18
    public static let verticalInset: CGFloat = 18
    public static var panelWidth: CGFloat {
        panelWidth(for: .glassPill, metrics: WellnessPopupSize.medium.metrics)
    }

    public static func panelWidth(for style: ReminderAnimationStyle, popupSize: WellnessPopupSize) -> CGFloat {
        panelWidth(for: style, metrics: popupSize.metrics)
    }

    public static func panelWidth(for style: ReminderAnimationStyle, metrics: WellnessPopupMetrics) -> CGFloat {
        let contentWidth: CGFloat
        switch style {
        case .glassPill, .glassOrb:
            contentWidth = metrics.pillMaxWidth + metrics.confirmButtonDiameter + 20
        }
        return contentWidth + (horizontalInset * 2)
    }

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var envReduceTransparency
    @Environment(\.colorSchemeContrast) var colorSchemeContrast
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @ObservedObject private var wellness = WellnessManager.shared
    @StateObject private var vm = WellnessReminderViewModel()
    @StateObject private var countdown = WellnessCountdownController()
    @StateObject private var orbClock = PostureRiseOrbClockController()

    let items: [WellnessReminderItem]
    let batchTotal: Int
    let isPreview: Bool
    let isPositionPinned: Bool
    let entranceEdgeOffset: CGSize
    let orbTravelDistance: CGFloat
    let onComplete: (WellnessReminderItem) -> Void
    let onAutoDismiss: () -> Void
    let onDismissAll: () -> Void
    let onPreferredHeightChange: ((CGFloat) -> Void)?

    public init(
        items: [WellnessReminderItem],
        batchTotal: Int = 1,
        isPreview: Bool = false,
        isPositionPinned: Bool = false,
        entranceEdgeOffset: CGSize = CGSize(width: 0, height: -34),
        orbTravelDistance: CGFloat = PostureRiseOrbKinematics.preferredLiveTravelDistance,
        onComplete: @escaping (WellnessReminderItem) -> Void,
        onAutoDismiss: (() -> Void)? = nil,
        onDismissAll: @escaping () -> Void,
        onPreferredHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.items = items
        self.batchTotal = max(1, batchTotal)
        self.isPreview = isPreview
        self.isPositionPinned = isPositionPinned
        self.entranceEdgeOffset = entranceEdgeOffset
        self.orbTravelDistance = orbTravelDistance
        self.onComplete = onComplete
        self.onAutoDismiss = onAutoDismiss ?? onDismissAll
        self.onDismissAll = onDismissAll
        self.onPreferredHeightChange = onPreferredHeightChange
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    public var body: some View {
        ZStack {
            switch settings.reminderStyle {
            case .glassOrb:
                glassOrbHost
            case .glassPill:
                glassPillHost(startsCollapsedAsOrb: false)
            }
        }
        .frame(maxWidth: settings.reminderStyle == .glassPill ? nil : .infinity, alignment: .center)
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: WellnessPanelHeightPreferenceKey.self, value: ceil(geo.size.height))
            }
        )
        .onPreferenceChange(WellnessPanelHeightPreferenceKey.self) { height in
            if height > 20 {
                onPreferredHeightChange?(height)
            }
        }
        .offset(x: vm.swipeDragOffsetX)
        .opacity(max(0.20, 1.0 - max(0.0, Double(vm.swipeDragOffsetX)) / 185.0))
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 16, coordinateSpace: .local)
                .onChanged { value in
                    guard !vm.isDismissing else { return }
                    let raw = value.translation.width
                    if abs(raw) >= 16 {
                        vm.isSwipingHorizontally = true
                        countdown.setPaused(true)
                    }
                    if vm.isSwipingHorizontally {
                        vm.swipeDragOffsetX = max(-14, raw)
                    }
                }
                .onEnded { value in
                    guard !vm.isDismissing else { return }
                    let dragged = value.translation.width
                    let predicted = value.predictedEndTranslation.width
                    if dragged >= 56 || predicted >= 110 {
                        vm.isDismissing = true
                        countdown.stop()
                        WellnessManager.shared.dismissBySwipingRight(fromDragOffset: vm.swipeDragOffsetX)
                    } else {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.26, dampingFraction: 0.72)) {
                            vm.swipeDragOffsetX = 0
                        }
                        let viewModel = vm
                        let timer = countdown
                        let hovered = vm.isHovered
                        let singlePreviewPause = isPreview && items.count <= 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak viewModel, weak timer] in
                            viewModel?.isSwipingHorizontally = false
                            if !singlePreviewPause {
                                timer?.setPaused(hovered)
                            }
                        }
                    }
                }
        )
        .id(settings.reminderStyle.rawValue)
    }

    private var effectivePositionPinned: Bool {
        isPositionPinned || (isPreview && wellness.isPositionPreviewPinned)
    }

    // MARK: - Glass Orb Signature Host (Single-Clock Auto-Hide Storyboard & Posture Rise -> Expands to Pill on Click)
    private var glassOrbHost: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drop shoulders & relax jaw", icon: "figure.walk", kind: "posture")
        let hasMoreInSequence = items.count > 1

        let metrics = WellnessPopupMetrics(scale: settings.wellnessPopupScale)
        let activeDuration = settings.wellnessPopupDuration
        let pinned = effectivePositionPinned

        func finishOrAdvance() {
            if hasMoreInSequence {
                onComplete(item)
            } else {
                onAutoDismiss()
            }
        }

        return ZStack(alignment: .top) {
            if vm.isGlassOrbExpanded {
                LiquidGlassPillView(
                    items: items,
                    batchTotal: batchTotal,
                    holdToConfirm: settings.holdToConfirmEnabled,
                    startsCollapsedAsOrb: false,
                    popupScale: settings.wellnessPopupScale,
                    onScreenDuration: activeDuration,
                    countdownProgress: countdown.remainingFraction,
                    isPreview: isPreview,
                    entranceEdgeOffset: .zero,
                    onHoverChanged: { [weak vm, weak orbClock, weak countdown] hovering in
                        if !pinned {
                            countdown?.setPaused(hovering || (vm?.isSwipingHorizontally ?? false))
                        }
                        vm?.glassOrbCollapseWorkItem?.cancel()
                        if hovering {
                            vm?.isHovered = true
                        } else {
                            vm?.isHovered = false
                            let collapseWork = DispatchWorkItem { [weak vm, weak orbClock] in
                                guard let vm, !vm.isHovered, !vm.isDismissing else { return }
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                    vm.isGlassOrbExpanded = false
                                }
                                if pinned {
                                    orbClock?.resumeParkedState()
                                } else {
                                    countdown?.stop()
                                    orbClock?.resumeFromExpansionAndAutoHide(reduceMotion: reduceMotion) {
                                        finishOrAdvance()
                                    }
                                }
                            }
                            vm?.glassOrbCollapseWorkItem = collapseWork
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: collapseWork)
                        }
                    },
                    onConfirmCurrent: { confirmed in
                        guard !vm.isSwipingHorizontally && !vm.isDismissing else { return }
                        if !hasMoreInSequence {
                            countdown.stop()
                        }
                        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                        HapticFeedbackService.shared.buttonTap()
                        WellnessManager.shared.completeTinyWin(confirmed)
                    },
                    onDismissAll: {
                        guard !vm.isDismissing else { return }
                        countdown.stop()
                        WellnessManager.shared.dismissBySwipingRight(fromDragOffset: 0)
                    }
                )
                .padding(.horizontal, Self.horizontalInset)
                .padding(.vertical, Self.verticalInset)
                .transition(.scale(scale: 0.88).combined(with: .opacity))
            } else {
                PostureRiseOrbView(
                    item: item,
                    orbDiameter: metrics.orbDiameter,
                    travelDistance: orbTravelDistance,
                    preset: settings.orbColorPreset,
                    colorTheme: settings.colorTheme,
                    isExternalExpanded: vm.isGlassOrbExpanded,
                    clock: orbClock,
                    onClickExpand: {
                        guard !vm.isDismissing && !vm.isGlassOrbExpanded else { return }
                        vm.glassOrbCollapseWorkItem?.cancel()
                        orbClock.pauseForExpansion()
                        if !pinned {
                            countdown.start(duration: activeDuration, initialPause: false) {
                                finishOrAdvance()
                            }
                        }
                        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.32, dampingFraction: 0.78)) {
                            vm.isGlassOrbExpanded = true
                        }
                    }
                )
                .padding(.horizontal, Self.horizontalInset)
                .padding(.vertical, Self.verticalInset)
                .transition(.opacity)
            }
        }
        .onChange(of: items.first?.id) { [weak vm, weak orbClock, weak countdown] _ in
            vm?.isGlassOrbExpanded = false
            vm?.glassOrbCollapseWorkItem?.cancel()
            countdown?.stop()
            if pinned {
                orbClock?.startEntrance(kind: item.kind, reduceMotion: reduceMotion, continuousOneShot: false, totalDuration: activeDuration)
            } else {
                orbClock?.startEntrance(kind: item.kind, reduceMotion: reduceMotion, continuousOneShot: true, totalDuration: activeDuration) {
                    finishOrAdvance()
                }
            }
        }
        .onChange(of: settings.wellnessPopupDuration) { [weak vm, weak orbClock, weak countdown] newDuration in
            guard !pinned else { return }
            if vm?.isGlassOrbExpanded == true {
                countdown?.start(duration: newDuration, initialPause: vm?.isHovered ?? false) {
                    finishOrAdvance()
                }
            } else {
                orbClock?.scheduleRemainingExit(totalDuration: newDuration, reduceMotion: reduceMotion) {
                    finishOrAdvance()
                }
            }
        }
        .onChange(of: wellness.isPositionPreviewPinned) { [weak orbClock, weak countdown, weak vm] nowPinned in
            if nowPinned {
                orbClock?.pauseForExpansion()
                orbClock?.resumeParkedState()
                countdown?.stop()
            } else if vm?.isGlassOrbExpanded == true {
                countdown?.start(duration: settings.wellnessPopupDuration, initialPause: vm?.isHovered ?? false) {
                    finishOrAdvance()
                }
            } else {
                orbClock?.scheduleRemainingExit(totalDuration: settings.wellnessPopupDuration, reduceMotion: reduceMotion) {
                    finishOrAdvance()
                }
            }
        }
        .onChange(of: wellness.gracefulOrbExitToken) { [weak orbClock, weak countdown, weak vm] token in
            guard token != nil else { return }
            vm?.glassOrbCollapseWorkItem?.cancel()
            countdown?.stop()
            if vm?.isGlassOrbExpanded == true {
                withAnimation(.easeOut(duration: 0.14)) {
                    vm?.isGlassOrbExpanded = false
                }
            }
            orbClock?.beginExitSequence(reduceMotion: reduceMotion) {
                finishOrAdvance()
            }
        }
        .onAppear { [weak countdown, weak orbClock, weak vm] in
            vm?.isGlassOrbExpanded = false
            countdown?.stop()
            if pinned {
                orbClock?.startEntrance(kind: item.kind, reduceMotion: reduceMotion, continuousOneShot: false, totalDuration: activeDuration)
            } else {
                orbClock?.startEntrance(kind: item.kind, reduceMotion: reduceMotion, continuousOneShot: true, totalDuration: activeDuration) {
                    finishOrAdvance()
                }
            }
        }
        .onDisappear {
            vm.glassOrbCollapseWorkItem?.cancel()
            countdown.stop()
            orbClock.stopAll()
        }
    }

    // MARK: - Unified Glass Pill & Orb Host (with Timed Collapse & Automatic Stack Support)
    private func glassPillHost(startsCollapsedAsOrb: Bool) -> some View {
        let item = items.first ?? WellnessReminderItem(title: "Slow blink ×3 softly", icon: "eye.fill", kind: "blink")
        let hasMoreInSequence = items.count > 1
        let activeDuration = settings.wellnessPopupDuration
        let pinned = effectivePositionPinned

        func startPillTimer(_ duration: TimeInterval) {
            if hasMoreInSequence {
                let stepDuration: TimeInterval = isPreview ? min(duration, 4.2) : duration
                countdown.start(duration: stepDuration, initialPause: false) {
                    onComplete(item)
                }
            } else if !pinned {
                countdown.start(duration: duration, initialPause: false) {
                    if !startsCollapsedAsOrb {
                        WellnessManager.shared.parkUnattendedPillAndAdvanceQueue(item)
                    } else {
                        onAutoDismiss()
                    }
                }
            } else {
                countdown.stop()
            }
        }

        let pillTravel = (pinned || reduceMotion)
            ? 0
            : GlassPillGeometry(metrics: WellnessPopupMetrics(scale: settings.wellnessPopupScale)).riseTravel

        return LiquidGlassPillView(
            items: items,
            batchTotal: batchTotal,
            holdToConfirm: settings.holdToConfirmEnabled,
            startsCollapsedAsOrb: startsCollapsedAsOrb,
            popupScale: settings.wellnessPopupScale,
            onScreenDuration: activeDuration,
            countdownProgress: countdown.remainingFraction,
            isPreview: isPreview,
            isPositionPinned: pinned,
            entranceEdgeOffset: entranceEdgeOffset,
            riseTravelDistance: pillTravel,
            onHoverChanged: { hovering in
                if !pinned {
                    countdown.setPaused(hovering || vm.isSwipingHorizontally)
                }
            },
            onConfirmBegin: {
                if !hasMoreInSequence {
                    countdown.stop()
                }
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                HapticFeedbackService.shared.buttonTap()
            },
            onConfirmCurrent: { confirmed in
                guard !vm.isSwipingHorizontally && !vm.isDismissing else { return }
                if !hasMoreInSequence {
                    countdown.stop()
                }
                WellnessManager.shared.completeTinyWin(confirmed, immediateWindowClose: !hasMoreInSequence)
            },
            onDismissAll: {
                guard !vm.isDismissing else { return }
                countdown.stop()
                WellnessManager.shared.dismissBySwipingRight(fromDragOffset: 0)
            }
        )
        .padding(.horizontal, Self.horizontalInset)
        .padding(.vertical, Self.verticalInset)
        .onChange(of: items.first?.id) { _ in
            startPillTimer(settings.wellnessPopupDuration)
        }
        .onChange(of: settings.wellnessPopupDuration) { newDuration in
            guard !pinned else { return }
            startPillTimer(newDuration)
        }
        .onChange(of: wellness.isPositionPreviewPinned) { nowPinned in
            if nowPinned {
                countdown.stop()
            } else {
                startPillTimer(settings.wellnessPopupDuration)
            }
        }
        .onAppear {
            startPillTimer(activeDuration)
        }
        .onDisappear {
            countdown.stop()
        }
    }
}

#if DEBUG
// MARK: - SwiftUI Previews Across Pill & Orb, Dark/Light & 3 Backdrops
struct WellnessReminderOverlay_Previews: PreviewProvider {
    private static let allKinds: [WellnessReminderItem] = [
        WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water"),
        WellnessReminderItem(title: "Slow blink ×3 softly", icon: "eye.fill", kind: "blink"),
        WellnessReminderItem(title: "Drop shoulders & jaw", icon: "figure.walk", kind: "posture"),
        WellnessReminderItem(title: "Stand & reach 10s", icon: "figure.arms.open", kind: "stretch"),
        WellnessReminderItem(title: "Inhale 4s · exhale 6s", icon: "wind", kind: "breath")
    ]

    private enum PreviewBackdrop {
        case pureBlack
        case pureWhite
        case busyPhoto

        @ViewBuilder
        var backgroundView: some View {
            switch self {
            case .pureBlack:
                Color.black
            case .pureWhite:
                Color.white
            case .busyPhoto:
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.08, green: 0.42, blue: 0.68),
                            Color(red: 0.78, green: 0.24, blue: 0.46),
                            Color(red: 0.95, green: 0.62, blue: 0.16),
                            Color(red: 0.12, green: 0.56, blue: 0.40)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 240, height: 240)
                        .offset(x: -110, y: -120)
                        .blur(radius: 18)
                    Circle()
                        .fill(Color.black.opacity(0.42))
                        .frame(width: 260, height: 260)
                        .offset(x: 90, y: 110)
                        .blur(radius: 16)
                    LinearGradient(
                        colors: [Color.yellow.opacity(0.32), Color.clear, Color.cyan.opacity(0.35)],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                }
            }
        }
    }

    private static func glassPillColumn(
        colorScheme: ColorScheme,
        backdrop: PreviewBackdrop,
        holdToConfirm: Bool,
        startsCollapsed: Bool
    ) -> some View {
        VStack(spacing: 16) {
            LiquidGlassPillView(
                items: [allKinds[1]],
                batchTotal: 1,
                holdToConfirm: holdToConfirm,
                startsCollapsedAsOrb: startsCollapsed,
                countdownProgress: 0.78,
                isPreview: true,
                onConfirmCurrent: { _ in }
            )

            LiquidGlassPillView(
                items: [allKinds[0], allKinds[2], allKinds[4]],
                batchTotal: 3,
                holdToConfirm: holdToConfirm,
                startsCollapsedAsOrb: startsCollapsed,
                countdownProgress: 0.65,
                isPreview: true,
                onConfirmCurrent: { _ in }
            )
        }
        .padding(20)
        .frame(width: 388)
        .background(backdrop.backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .preferredColorScheme(colorScheme)
    }

    private static func glassOrbRow(colorScheme: ColorScheme, backdrop: PreviewBackdrop) -> some View {
        HStack(spacing: 16) {
            ForEach(allKinds, id: \.kind) { item in
                Circle()
                    .fill(Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 0.88))
                    .frame(width: 34, height: 34)
                    .overlay(
                        OrbAnimatedGlyphView(kind: item.kind, size: 17, tintColor: .white)
                    )
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75))
                    .shadow(color: Color.black.opacity(0.32), radius: 6, y: 2.5)
            }
        }
        .padding(24)
        .background(backdrop.backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .preferredColorScheme(colorScheme)
    }

    private static func glassPillTriShowcase(
        colorScheme: ColorScheme,
        holdToConfirm: Bool,
        startsCollapsed: Bool
    ) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                glassPillColumn(colorScheme: colorScheme, backdrop: .pureBlack, holdToConfirm: holdToConfirm, startsCollapsed: startsCollapsed)
                glassPillColumn(colorScheme: colorScheme, backdrop: .pureWhite, holdToConfirm: holdToConfirm, startsCollapsed: startsCollapsed)
                glassPillColumn(colorScheme: colorScheme, backdrop: .busyPhoto, holdToConfirm: holdToConfirm, startsCollapsed: startsCollapsed)
            }
            HStack(spacing: 14) {
                glassOrbRow(colorScheme: colorScheme, backdrop: .pureBlack)
                glassOrbRow(colorScheme: colorScheme, backdrop: .pureWhite)
                glassOrbRow(colorScheme: colorScheme, backdrop: .busyPhoto)
            }
        }
        .padding(12)
        .preferredColorScheme(colorScheme)
    }

    static var previews: some View {
        Group {
            glassPillTriShowcase(colorScheme: .dark, holdToConfirm: false, startsCollapsed: false)
                .previewDisplayName("Glass Pill & Stacked · Dark (Black / White / Busy Photo)")

            glassPillTriShowcase(colorScheme: .light, holdToConfirm: true, startsCollapsed: false)
                .previewDisplayName("Glass Pill Hold & Orb · Light (Black / White / Busy Photo)")

            glassPillTriShowcase(colorScheme: .dark, holdToConfirm: false, startsCollapsed: true)
                .previewDisplayName("Glass Orb Droplets · Dark (Black / White / Busy Photo)")
        }
    }
}
#endif
