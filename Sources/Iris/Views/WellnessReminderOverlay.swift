import SwiftUI
import AppKit

public struct WellnessReminderItem: Identifiable, Equatable {
    public let id = UUID()
    public let title: String
    public let icon: String
    public let kind: String
    public let character: MascotCharacter?

    public init(title: String, icon: String, kind: String, character: MascotCharacter? = nil) {
        self.title = title
        self.icon = icon
        self.kind = kind
        self.character = character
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

    // Card Entrance, Hover & Press State (no continuous repeatForever bobbing)
    @Published var entranceOffsetY: CGFloat = -14.0
    @Published var cardScale: CGFloat = 0.94
    @Published var cardTilt: Double = 0.0
    @Published var isHovered: Bool = false
    @Published var isCardPressed: Bool = false
    @Published var isActionPressed: Bool = false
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

    // MARK: - Unified Card Entrance & Completion Transitions
    func startCardEntrance(variant: WellnessPopupVisualVariant, reduceMotion: Bool) {
        autoDismissWorkItem?.cancel()
        isDismissing = false
        isCardPressed = false
        isActionPressed = false

        if reduceMotion {
            entranceOffsetY = 0
            cardScale = 1.0
            cardTilt = 0.0
            contentOpacity = 0.0
            exitOpacity = 0.0
            withAnimation(.easeOut(duration: 0.18)) {
                self.contentOpacity = 1.0
                self.exitOpacity = 1.0
            }
        } else {
            entranceOffsetY = variant == .playful ? -12.0 : -8.0
            cardScale = variant == .playful ? 0.93 : 0.96
            cardTilt = variant == .playful ? -1.4 : 0.0
            contentOpacity = 1.0
            exitOpacity = 0.0

            withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                self.entranceOffsetY = 0
                self.cardScale = 1.0
                self.exitOpacity = 1.0
                self.cardTilt = 0.0
            }
        }
    }

    func triggerCardCompletion(
        isLastItem: Bool,
        reduceMotion: Bool,
        completion: @escaping () -> Void
    ) {
        guard !isDismissing else { return }
        autoDismissWorkItem?.cancel()
        triggerCompletionBurst()

        if isLastItem {
            triggerCardDismissal(reduceMotion: reduceMotion, completion: completion)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                withAnimation(.easeOut(duration: 0.14)) {
                    self?.isCardPressed = false
                    self?.isActionPressed = false
                    completion()
                }
            }
        }
    }

    func triggerCardDismissal(reduceMotion: Bool, completion: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        autoDismissWorkItem?.cancel()

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.18)) {
                self.exitOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.19) { completion() }
        } else {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                self.cardScale = 0.94
                self.entranceOffsetY = -8.0
                self.exitOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { completion() }
        }
    }
}

// MARK: - Interactive Button Styles (Flattens Card Tilt While Pressed Without Gesture Blocking)
private struct WellnessCardBodyButtonStyle: ButtonStyle {
    let onPressedChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { pressed in
                onPressedChanged(pressed)
            }
    }
}

private struct WellnessActionPillButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let variant: WellnessPopupVisualVariant
    let palette: WellnessPopupPalette
    let increaseContrast: Bool
    let metrics: WellnessPopupMetrics
    let onPressedChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let isPlayful = (variant == .playful)
        let travelY: CGFloat = (!reduceMotion && pressed && isPlayful) ? 1.5 : 0.0
        let bevelOffset: CGFloat = (pressed && !reduceMotion) ? 1.0 : 2.5
        let cornerRadius: CGFloat = max(8, 10 * metrics.scaleFactor)

        configuration.label
            .foregroundColor(palette.buttonTextInk)
            .padding(.horizontal, max(9, round(10 * metrics.scaleFactor)))
            .frame(minHeight: metrics.cardActionMinHeight)
            .offset(y: travelY)
            .background(
                ZStack {
                    if isPlayful {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(palette.buttonBevel)
                            .offset(y: bevelOffset)
                    }
                    ZStack {
                        if isPlayful {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(palette.buttonBacking)
                        }
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(palette.buttonFill)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(palette.buttonBorder, lineWidth: increaseContrast ? 1.4 : 0.5)
                    )
                    .offset(y: travelY)
                }
            )
            .padding(.bottom, isPlayful ? 2.5 : 0)
            .opacity(pressed && reduceMotion ? 0.78 : (pressed && !isPlayful ? 0.84 : 1.0))
            .scaleEffect((!reduceMotion && pressed && !isPlayful) ? 0.97 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .animation(reduceMotion ? .easeInOut(duration: 0.1) : .spring(response: 0.18, dampingFraction: 0.68), value: pressed)
            .onChange(of: pressed) { newValue in
                onPressedChanged(newValue)
            }
    }
}

public struct WellnessReminderFloatingView: View {
    public static let cardWidth: CGFloat = 352
    public static let horizontalInset: CGFloat = 18
    public static let verticalInset: CGFloat = 18
    public static var panelWidth: CGFloat { cardWidth + (horizontalInset * 2) }

    public static func panelWidth(for style: ReminderAnimationStyle, popupSize: WellnessPopupSize) -> CGFloat {
        panelWidth(for: style, metrics: popupSize.metrics)
    }

    public static func panelWidth(for style: ReminderAnimationStyle, metrics: WellnessPopupMetrics) -> CGFloat {
        let contentWidth: CGFloat
        switch style {
        case .mascotCard:
            contentWidth = metrics.cardWidth
        case .glassPill, .glassOrb:
            contentWidth = max(metrics.cardWidth, metrics.pillMaxWidth + metrics.confirmButtonDiameter + 20)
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
            case .mascotCard:
                polishedCardHost(
                    variant: WellnessPopupVisualVariant.resolve(
                        reminderAnimation: settings.reminderAnimation,
                        uiStyle: settings.uiStyle
                    )
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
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
        .id(settings.reminderStyle == .mascotCard ? items.map { $0.id.uuidString }.joined() : settings.reminderStyle.rawValue)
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
                        AudioPlayerService.shared.playPlayfulCelebration()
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
                    onAutoDismiss()
                }
            } else {
                countdown.stop()
            }
        }

        return LiquidGlassPillView(
            items: items,
            batchTotal: batchTotal,
            holdToConfirm: settings.holdToConfirmEnabled,
            startsCollapsedAsOrb: startsCollapsedAsOrb,
            popupScale: settings.wellnessPopupScale,
            onScreenDuration: activeDuration,
            countdownProgress: countdown.remainingFraction,
            isPreview: isPreview,
            entranceEdgeOffset: entranceEdgeOffset,
            onHoverChanged: { hovering in
                if !pinned {
                    countdown.setPaused(hovering || vm.isSwipingHorizontally)
                }
            },
            onConfirmCurrent: { confirmed in
                guard !vm.isSwipingHorizontally && !vm.isDismissing else { return }
                if !hasMoreInSequence {
                    countdown.stop()
                }
                AudioPlayerService.shared.playPlayfulCelebration()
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

    private func polishedCardHost(variant: WellnessPopupVisualVariant) -> some View {
        let item = items.first ?? WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink")
        let effectiveCharacter = item.character ?? settings.activeMascot
        let hasMoreInSequence = items.count > 1
        let total = max(batchTotal, items.count)
        let currentIndex = max(1, total - items.count + 1)
        let stepBadge: String? = total > 1 ? "\(currentIndex) / \(total)" : nil
        let isAnyPressed = vm.isCardPressed || vm.isActionPressed
        let activeTilt: Double = (reduceMotion || isAnyPressed)
            ? 0.0
            : (vm.cardTilt + (vm.isHovered ? (variant == .playful ? -1.25 : -0.6) : 0.0))
        let clampedTilt = max(-2.0, min(2.0, activeTilt))
        let hoverOffsetY: CGFloat = reduceMotion ? 0.0 : (isAnyPressed ? (variant == .playful ? 1.5 : 0.5) : (vm.isHovered ? -1.5 : 0.0))
        let hoverScale: CGFloat = reduceMotion ? 1.0 : (vm.cardScale * (isAnyPressed ? 0.985 : (vm.isHovered ? 1.01 : 1.0)))

        return WellnessReminderCardView(
            item: item,
            character: effectiveCharacter,
            showCompanion: settings.companionEnabled,
            variant: variant,
            colorTheme: settings.colorTheme,
            popupSize: settings.wellnessPopupSize,
            popupScale: settings.wellnessPopupScale,
            deckBadge: stepBadge,
            countdownProgress: countdown.remainingFraction,
            isHovered: vm.isHovered,
            isCardPressed: vm.isCardPressed,
            isActionPressed: vm.isActionPressed,
            isCompletionTriggered: vm.isCompletedTriggered,
            reduceTransparencyOverride: envReduceTransparency || glassManager.systemReduceTransparency,
            increaseContrastOverride: (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast,
            onCardPressedChanged: { pressed in
                vm.isCardPressed = pressed
            },
            onActionPressedChanged: { pressed in
                vm.isActionPressed = pressed
            },
            onCardTap: {
                guard !vm.isSwipingHorizontally && !vm.isDismissing else { return }
                countdown.stop()
                if variant == .playful {
                    AudioPlayerService.shared.playPlayfulCelebration()
                } else {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                }
                HapticFeedbackService.shared.buttonTap()
                vm.triggerCardCompletion(isLastItem: !hasMoreInSequence, reduceMotion: reduceMotion) {
                    onComplete(item)
                }
            },
            onActionTap: {
                guard !vm.isSwipingHorizontally && !vm.isDismissing else { return }
                countdown.stop()
                vm.triggerCardCompletion(isLastItem: !hasMoreInSequence, reduceMotion: reduceMotion) {
                    WellnessManager.shared.completeTinyWin(item)
                }
            },
            onSwipeDismissAction: {
                guard !vm.isDismissing else { return }
                countdown.stop()
                WellnessManager.shared.dismissBySwipingRight(fromDragOffset: 0)
            }
        )
        .padding(.horizontal, Self.horizontalInset)
        .padding(.vertical, Self.verticalInset)
        .offset(y: (reduceMotion ? 0 : vm.entranceOffsetY) + hoverOffsetY)
        .rotationEffect(.degrees(clampedTilt))
        .scaleEffect(hoverScale, anchor: .center)
        .opacity(vm.exitOpacity)
        .onHover { hovering in
            let hoverAnim: Animation = reduceMotion
                ? .easeInOut(duration: 0.14)
                : .spring(response: 0.22, dampingFraction: 0.78)
            withAnimation(hoverAnim) {
                vm.isHovered = hovering
            }
            if !effectivePositionPinned {
                countdown.setPaused(hovering || vm.isSwipingHorizontally)
            }
        }
        .onChange(of: settings.wellnessPopupDuration) { [weak vm, weak countdown] newDuration in
            guard !effectivePositionPinned, let vm else { return }
            if hasMoreInSequence {
                let stepDuration: TimeInterval = isPreview ? min(newDuration, 4.2) : newDuration
                countdown?.start(duration: stepDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) { onComplete(item) }
                }
            } else {
                countdown?.start(duration: newDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) { onAutoDismiss() }
                }
            }
        }
        .onChange(of: wellness.isPositionPreviewPinned) { [weak vm, weak countdown] nowPinned in
            if nowPinned {
                countdown?.stop()
            } else if let vm {
                countdown?.start(duration: settings.wellnessPopupDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) { onAutoDismiss() }
                }
            }
        }
        .onAppear { [weak vm, weak countdown] in
            guard let vm = vm else { return }
            vm.startCardEntrance(variant: variant, reduceMotion: reduceMotion)
            let activeDuration = settings.wellnessPopupDuration
            if hasMoreInSequence {
                let stepDuration: TimeInterval = isPreview ? min(activeDuration, 4.2) : activeDuration
                countdown?.start(duration: stepDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm = vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) {
                        onComplete(item)
                    }
                }
            } else if !effectivePositionPinned {
                countdown?.start(duration: activeDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm = vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) {
                        onAutoDismiss()
                    }
                }
            } else {
                countdown?.stop()
            }
        }
        .onDisappear {
            countdown.stop()
            vm.cancelAutoDismiss()
        }
    }
}

// MARK: - Standalone Card Surface Component (Previewable Across Variants, Contrast & 3 Backdrops)
public struct WellnessReminderCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    let item: WellnessReminderItem
    let character: MascotCharacter
    let showCompanion: Bool
    let variant: WellnessPopupVisualVariant
    let colorTheme: IrisColorTheme
    let metrics: WellnessPopupMetrics
    let deckBadge: String?
    let countdownProgress: Double
    let isHovered: Bool
    let isCardPressed: Bool
    let isActionPressed: Bool
    let isCompletionTriggered: Bool
    let reduceTransparencyOverride: Bool
    let increaseContrastOverride: Bool
    let onCardPressedChanged: (Bool) -> Void
    let onActionPressedChanged: (Bool) -> Void
    let onCardTap: () -> Void
    let onActionTap: () -> Void
    let onSwipeDismissAction: () -> Void

    public init(
        item: WellnessReminderItem,
        character: MascotCharacter = .ollie,
        showCompanion: Bool = true,
        variant: WellnessPopupVisualVariant,
        colorTheme: IrisColorTheme = .biophilicSage,
        popupSize: WellnessPopupSize = .medium,
        popupScale: Double? = nil,
        deckBadge: String? = nil,
        countdownProgress: Double = 1.0,
        isHovered: Bool = false,
        isCardPressed: Bool = false,
        isActionPressed: Bool = false,
        isCompletionTriggered: Bool = false,
        reduceTransparencyOverride: Bool = false,
        increaseContrastOverride: Bool = false,
        onCardPressedChanged: @escaping (Bool) -> Void = { _ in },
        onActionPressedChanged: @escaping (Bool) -> Void = { _ in },
        onCardTap: @escaping () -> Void = {},
        onActionTap: @escaping () -> Void = {},
        onSwipeDismissAction: @escaping () -> Void = {}
    ) {
        self.item = item
        self.character = character
        self.showCompanion = showCompanion
        self.variant = variant
        self.colorTheme = colorTheme
        self.metrics = WellnessPopupMetrics(scale: popupScale ?? Double(popupSize.scaleFactor))
        self.deckBadge = deckBadge
        self.countdownProgress = countdownProgress
        self.isHovered = isHovered
        self.isCardPressed = isCardPressed
        self.isActionPressed = isActionPressed
        self.isCompletionTriggered = isCompletionTriggered
        self.reduceTransparencyOverride = reduceTransparencyOverride
        self.increaseContrastOverride = increaseContrastOverride
        self.onCardPressedChanged = onCardPressedChanged
        self.onActionPressedChanged = onActionPressedChanged
        self.onCardTap = onCardTap
        self.onActionTap = onActionTap
        self.onSwipeDismissAction = onSwipeDismissAction
    }

    public var body: some View {
        let cornerRadius: CGFloat = metrics.cardCornerRadius
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = colorScheme == .dark
        let spec = WellnessPopupCategorySpec.forKind(item.kind)
        let balancedHeadline = WellnessPopupTextLayout.balanceTrailingOrphan(item.title)
        let palette = WellnessPopupPalette.resolve(
            kind: item.kind,
            variant: variant,
            colorTheme: colorTheme,
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparencyOverride,
            increaseContrast: increaseContrastOverride
        )
        let outerBorderWidth: CGFloat = increaseContrastOverride ? 1.5 : 0.5
        let onePixelThickness: CGFloat = 1.0 / max(1.0, displayScale)
        let isAnyPressed = isCardPressed || isActionPressed

        ZStack {
            // Translucent Frosted Card Surface + Faint Accent Wash + 1px Top Highlight + Interior Bottom Countdown Bar
            ZStack {
                if !reduceTransparencyOverride {
                    VisualEffectBlur(
                        material: variant == .classic ? .hudWindow : .popover,
                        blendingMode: .behindWindow,
                        cornerRadius: cornerRadius,
                        alpha: 1.0
                    )
                }

                shape.fill(palette.surfaceBase)
                shape.fill(palette.accentWash)

                if variant == .classic && !reduceTransparencyOverride {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.04 : 0.14),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }

                // 1px inner top specular highlight hugging the continuous corners
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                palette.innerTopHighlight,
                                palette.innerTopHighlight.opacity(0.28),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: onePixelThickness
                    )
                    .padding(outerBorderWidth)
                    .allowsHitTesting(false)

                // Thin auto-dismiss progress line along the bottom interior edge (pauses on hover)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    GeometryReader { geo in
                        let fraction = CGFloat(max(0.0, min(1.0, countdownProgress)))
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(palette.progressTrack)
                            Rectangle()
                                .fill(palette.progressFill)
                                .frame(width: max(0, geo.size.width * fraction))
                        }
                    }
                    .frame(height: 1.5)
                }
                .allowsHitTesting(false)
            }
            .clipShape(shape)
            .overlay(
                shape
                    .strokeBorder(palette.outerBorder, lineWidth: outerBorderWidth)
                    .allowsHitTesting(false)
            )

            // Single Horizontal Row on 4/8pt Grid: Centered Left Avatar + Text Block + Trailing CTA
            HStack(alignment: .center, spacing: metrics.cardRowSpacing) {
                Button(action: onCardTap) {
                    ZStack {
                        if showCompanion {
                            Circle()
                                .fill(palette.avatarDiscFill)
                                .frame(width: metrics.avatarDiscSize, height: metrics.avatarDiscSize)

                            Circle()
                                .strokeBorder(palette.avatarRingColor, lineWidth: increaseContrastOverride ? 1.5 : 1.25)
                                .frame(width: metrics.avatarDiscSize, height: metrics.avatarDiscSize)

                            // actionKind: nil preserves natural 3.2-5.8s idle blink loop inside IrisMascotView
                            IrisMascotView(
                                size: metrics.mascotSize,
                                mood: isAnyPressed ? .celebrating : .idle,
                                character: character,
                                actionKind: nil
                            )
                            .frame(width: metrics.mascotSize + 1, height: metrics.mascotSize + 1)
                        } else {
                            Circle()
                                .fill(palette.categoryInk.color.opacity(isDark ? 0.16 : 0.12))
                                .frame(width: metrics.avatarDiscSize, height: metrics.avatarDiscSize)

                            Circle()
                                .strokeBorder(palette.avatarRingColor, lineWidth: increaseContrastOverride ? 1.5 : 0.75)
                                .frame(width: metrics.avatarDiscSize, height: metrics.avatarDiscSize)

                            Image(systemName: spec.actionSymbol)
                                .font(.system(size: round(16 * min(1.5, metrics.scaleFactor)), weight: .semibold))
                                .foregroundColor(palette.categoryInk.color)
                        }
                    }
                    .accessibilityHidden(true)
                }
                .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                .accessibilityHidden(true)

                Button(action: onCardTap) {
                    VStack(alignment: .leading, spacing: max(2, round(3 * metrics.scaleFactor))) {
                        HStack(alignment: .center, spacing: 5) {
                            Text(spec.categoryLabel)
                                .font(.system(size: metrics.categoryFontSize, weight: .semibold, design: .rounded))
                                .tracking(0.8)
                                .foregroundColor(palette.categoryInk.color)

                            if let badge = deckBadge {
                                Text(badge)
                                    .font(.system(size: max(8.5, metrics.categoryFontSize - 1), weight: .semibold, design: .rounded))
                                    .foregroundColor(palette.secondaryText)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(
                                        Capsule()
                                            .fill(palette.secondaryText.opacity(isDark ? 0.16 : 0.10))
                                    )
                            }
                        }

                        Text(balancedHeadline)
                            .font(.system(size: metrics.headlineFontSize, weight: .medium, design: .rounded))
                            .foregroundColor(palette.primaryText)
                            .lineLimit(2)
                            .truncationMode(.tail)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                .accessibilityLabel("\(spec.categoryLabel): \(item.title)")
                .accessibilityHint("Double-click to complete reminder, or swipe right to dismiss")

                Button(action: onActionTap) {
                    HStack(spacing: 5) {
                        Image(systemName: spec.actionSymbol)
                            .font(.system(size: max(10, round(11 * min(1.5, metrics.scaleFactor))), weight: .semibold))
                            .foregroundColor(palette.buttonIconInk)
                        Text(spec.actionVerb)
                            .font(.system(size: metrics.cardActionFontSize, weight: .semibold, design: .rounded))
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(
                    WellnessActionPillButtonStyle(
                        variant: variant,
                        palette: palette,
                        increaseContrast: increaseContrastOverride,
                        metrics: metrics,
                        onPressedChanged: onActionPressedChanged
                    )
                )
                .accessibilityLabel("\(spec.actionVerb), \(spec.categoryLabel.lowercased())")
                .accessibilityHint(spec.accessibilityHint)
            }
            .padding(.horizontal, metrics.cardPaddingH)
            .padding(.vertical, metrics.cardPaddingV)
        }
        .frame(width: metrics.cardWidth)
        .fixedSize(horizontal: false, vertical: true)
        .withPowBurst(isTriggered: isCompletionTriggered)
        .withPowRipple(isTriggered: isCompletionTriggered)
        .shadow(color: palette.contactShadowColor, radius: 2, x: 0, y: 1)
        .shadow(color: palette.dropShadowColor, radius: isHovered ? 7.5 : 6.5, x: 0, y: 2.5)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Dismiss reminder"), onSwipeDismissAction)
    }
}

#if DEBUG
// MARK: - SwiftUI Previews Across All 5 Types, Playful/Classic, 1- & 3-Line Copy, Dark/Light & 3 Backdrops
struct WellnessReminderOverlay_Previews: PreviewProvider {
    private static let allKinds: [(item: WellnessReminderItem, mascot: MascotCharacter)] = [
        (WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water", character: .barnaby), .barnaby),
        (WellnessReminderItem(title: "Slow blink ×3 softly", icon: "eye.fill", kind: "blink", character: .ollie), .ollie),
        (WellnessReminderItem(title: "Drop shoulders & jaw", icon: "figure.walk", kind: "posture", character: .koa), .koa),
        (WellnessReminderItem(title: "Stand & reach 10s", icon: "figure.arms.open", kind: "stretch", character: .pip), .pip),
        (WellnessReminderItem(title: "Inhale 4s · exhale 6s", icon: "wind", kind: "breath", character: .finley), .finley)
    ]

    private static func threeLineSample(kind: String, character: MascotCharacter) -> WellnessReminderItem {
        switch kind {
        case "water":
            return WellnessReminderItem(
                title: "Step away from focus for a moment, take three unhurried sips of cool water, and rest your gaze cleanly.",
                icon: "drop.fill",
                kind: "water",
                character: character
            )
        case "blink":
            return WellnessReminderItem(
                title: "Look past your display toward a quiet spot 20 feet away and complete three slow blinks to refresh tear film.",
                icon: "eye.fill",
                kind: "blink",
                character: character
            )
        case "posture":
            return WellnessReminderItem(
                title: "Notice if your chin drifted forward—un-hunch your shoulders, plant both feet flat, and lengthen your neck tall.",
                icon: "figure.walk",
                kind: "posture",
                character: character
            )
        case "stretch":
            return WellnessReminderItem(
                title: "Stand beside your desk, interlace fingers overhead cleanly, roll both wrists gently, and shake out neck tension.",
                icon: "figure.arms.open",
                kind: "stretch",
                character: character
            )
        default:
            return WellnessReminderItem(
                title: "Close your eyes gently for one slow four-second nasal inhale, pause briefly, and release a calm six-second exhale.",
                icon: "wind",
                kind: "breath",
                character: character
            )
        }
    }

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

    private static func variantColumn(
        variant: WellnessPopupVisualVariant,
        colorScheme: ColorScheme,
        backdrop: PreviewBackdrop,
        threeLine: Bool
    ) -> some View {
        VStack(spacing: 12) {
            ForEach(allKinds, id: \.item.kind) { pair in
                let displayItem = threeLine
                    ? threeLineSample(kind: pair.item.kind, character: pair.mascot)
                    : pair.item
                WellnessReminderCardView(
                    item: displayItem,
                    character: pair.mascot,
                    variant: variant,
                    colorTheme: .biophilicSage,
                    deckBadge: pair.item.kind == "posture" ? "1 / 5" : nil,
                    countdownProgress: 0.68,
                    isHovered: pair.item.kind == "blink"
                )
            }
        }
        .padding(20)
        .background(backdrop.backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .preferredColorScheme(colorScheme)
    }

    private static func triBackdropShowcase(
        variant: WellnessPopupVisualVariant,
        colorScheme: ColorScheme,
        threeLine: Bool
    ) -> some View {
        HStack(spacing: 14) {
            variantColumn(variant: variant, colorScheme: colorScheme, backdrop: .pureBlack, threeLine: threeLine)
            variantColumn(variant: variant, colorScheme: colorScheme, backdrop: .pureWhite, threeLine: threeLine)
            variantColumn(variant: variant, colorScheme: colorScheme, backdrop: .busyPhoto, threeLine: threeLine)
        }
        .padding(12)
        .preferredColorScheme(colorScheme)
    }

    private static func glassPillColumn(
        colorScheme: ColorScheme,
        backdrop: PreviewBackdrop,
        holdToConfirm: Bool,
        startsCollapsed: Bool
    ) -> some View {
        VStack(spacing: 16) {
            LiquidGlassPillView(
                items: [allKinds[1].item],
                batchTotal: 1,
                holdToConfirm: holdToConfirm,
                startsCollapsedAsOrb: startsCollapsed,
                countdownProgress: 0.78,
                isPreview: true,
                onConfirmCurrent: { _ in }
            )

            LiquidGlassPillView(
                items: [allKinds[0].item, allKinds[2].item, allKinds[4].item],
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
            ForEach(allKinds, id: \.item.kind) { pair in
                Circle()
                    .fill(Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 0.88))
                    .frame(width: 34, height: 34)
                    .overlay(
                        OrbAnimatedGlyphView(kind: pair.item.kind, size: 17, tintColor: .white)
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

            triBackdropShowcase(variant: .playful, colorScheme: .dark, threeLine: false)
                .previewDisplayName("Mascot Card Playful · Dark · 1-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .playful, colorScheme: .dark, threeLine: true)
                .previewDisplayName("Mascot Card Playful · Dark · 3-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .playful, colorScheme: .light, threeLine: false)
                .previewDisplayName("Mascot Card Playful · Light · 1-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .playful, colorScheme: .light, threeLine: true)
                .previewDisplayName("Mascot Card Playful · Light · 3-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .classic, colorScheme: .dark, threeLine: false)
                .previewDisplayName("Mascot Card Classic · Dark · 1-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .classic, colorScheme: .dark, threeLine: true)
                .previewDisplayName("Mascot Card Classic · Dark · 3-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .classic, colorScheme: .light, threeLine: false)
                .previewDisplayName("Mascot Card Classic · Light · 1-Line (Black / White / Busy Photo)")

            triBackdropShowcase(variant: .classic, colorScheme: .light, threeLine: true)
                .previewDisplayName("Mascot Card Classic · Light · 3-Line (Black / White / Busy Photo)")
        }
    }
}
#endif
