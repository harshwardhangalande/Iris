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
    var autoDismissWorkItem: DispatchWorkItem?
    var holdTimer: Timer?

    deinit {
        holdTimer?.invalidate()
        autoDismissWorkItem?.cancel()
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
    let onPressedChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let travelY: CGFloat = (!reduceMotion && pressed && variant == .playful) ? 1.5 : 0.0

        configuration.label
            .foregroundColor(palette.buttonTextInk)
            .padding(.horizontal, 11)
            .frame(minHeight: 28)
            .offset(y: travelY)
            .background(
                ZStack {
                    if variant == .playful {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.accentBevel.opacity(increaseContrast ? 0.95 : 0.86))
                            .offset(y: 2.0)
                    }
                    ZStack {
                        if variant == .playful {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(palette.buttonBacking)
                        }
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.buttonFill)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(palette.buttonBorder, lineWidth: increaseContrast ? 1.4 : 0.9)
                    )
                    .offset(y: travelY)
                }
            )
            .opacity(pressed && reduceMotion ? 0.75 : (pressed && variant == .classic ? 0.82 : 1.0))
            .scaleEffect((!reduceMotion && pressed && variant == .classic) ? 0.97 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .animation(reduceMotion ? .easeInOut(duration: 0.1) : .spring(response: 0.18, dampingFraction: 0.68), value: pressed)
            .onChange(of: pressed) { newValue in
                onPressedChanged(newValue)
            }
    }
}

public struct WellnessReminderFloatingView: View {
    public static let cardWidth: CGFloat = 344
    public static let horizontalInset: CGFloat = 22
    public static let verticalInset: CGFloat = 18
    public static var panelWidth: CGFloat { cardWidth + (horizontalInset * 2) }

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var envReduceTransparency
    @Environment(\.colorSchemeContrast) var colorSchemeContrast
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @StateObject private var vm = WellnessReminderViewModel()
    @StateObject private var countdown = WellnessCountdownController()

    let items: [WellnessReminderItem]
    let batchTotal: Int
    let isPreview: Bool
    let onComplete: (WellnessReminderItem) -> Void
    let onAutoDismiss: () -> Void
    let onDismissAll: () -> Void
    let onPreferredHeightChange: ((CGFloat) -> Void)?

    public init(
        items: [WellnessReminderItem],
        batchTotal: Int = 1,
        isPreview: Bool = false,
        onComplete: @escaping (WellnessReminderItem) -> Void,
        onAutoDismiss: (() -> Void)? = nil,
        onDismissAll: @escaping () -> Void,
        onPreferredHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.items = items
        self.batchTotal = max(1, batchTotal)
        self.isPreview = isPreview
        self.onComplete = onComplete
        self.onAutoDismiss = onAutoDismiss ?? onDismissAll
        self.onDismissAll = onDismissAll
        self.onPreferredHeightChange = onPreferredHeightChange
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    public var body: some View {
        let isOrbStyle = (settings.reminderAnimation == "orb")
        ZStack {
            switch settings.reminderAnimation.lowercased() {
            case "orb":
                centerExpandingOrbStyle
            case "held":
                heldButtonStyle
            case "combined":
                combinedStackStyle
            default:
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
        .id(items.map { $0.id.uuidString }.joined())
    }

    // MARK: - 1. Center Expanding Liquid Glass Orb (Matches Videos 1 & 2)
    private var centerExpandingOrbStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink")

        return Button(action: {
            vm.autoDismissWorkItem?.cancel()
            if settings.uiStyle == .playful {
                AudioPlayerService.shared.playPlayfulCelebration()
                HapticFeedbackService.shared.buttonTap()
            } else {
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
            }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                vm.orbScale = 0.0
                vm.orbOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                onComplete(item)
            }
        }) {
            VStack(spacing: 12) {
                ZStack {
                    // Outer Concentric Liquid Glass Ring
                    Circle()
                        .fill(.ultraThinMaterial.opacity(0.85))
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.65), Color.white.opacity(0.15), Color.cyan.opacity(0.35)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(color: Color.black.opacity(0.35), radius: 20, y: 10)

                    // Inner Vibrant Sunset Badge (Matches Screenshot & Videos: Pink-Orange Gradient)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.95, green: 0.32, blue: 0.58),
                                    Color(red: 0.98, green: 0.55, blue: 0.22)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .shadow(color: Color(red: 0.95, green: 0.32, blue: 0.58).opacity(0.45), radius: 12, y: 5)

                    // Center Animated Vector Glyphs with Airbnb Lottie
                    if item.kind == "blink" {
                        LottieView(name: "blink", speed: 1.2)
                            .frame(width: 48, height: 48)
                    } else if item.kind == "posture" {
                        LottieView(name: "posture", speed: 1.0)
                            .frame(width: 44, height: 44)
                    } else if item.kind == "water" {
                        LottieView(name: "water", speed: 1.0)
                            .frame(width: 46, height: 46)
                    } else {
                        Image(systemName: item.icon)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .withPowBurst(isTriggered: vm.isCompletedTriggered)
                .withPowRipple(isTriggered: vm.isCompletedTriggered)
                .satisfyingPopOnHover()

                // Floating Title Pill beneath orb
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .liquidGlassCapsule()
                    .shadow(color: Color.black.opacity(0.25), radius: 10, y: 5)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(vm.orbScale)
        .opacity(vm.orbOpacity)
        .onAppear { [weak vm] in
            guard let vm = vm else { return }
            vm.autoDismissWorkItem?.cancel()
            // Expand from center with liquid glass spring
            vm.orbScale = 0.0
            vm.orbOpacity = 0.0
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                vm.orbScale = 1.0
                vm.orbOpacity = 1.0
            }

            // Skip short auto-dismiss during preview (WellnessManager handles the 60s preview timeout)
            guard !isPreview else { return }

            let workItem = DispatchWorkItem { [weak vm] in
                guard let vm = vm else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    vm.orbScale = 0.0
                    vm.orbOpacity = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onAutoDismiss()
                }
            }
            vm.autoDismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.5, execute: workItem)
        }
        .onDisappear {
            vm.autoDismissWorkItem?.cancel()
        }
    }

    // MARK: - Unified Polished Floating Reminder Card (Playful 3D & Classic Liquid Glass)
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
            variant: variant,
            colorTheme: settings.colorTheme,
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
            if !(isPreview && !hasMoreInSequence) {
                countdown.setPaused(hovering || vm.isSwipingHorizontally)
            }
        }
        .onAppear { [weak vm, weak countdown] in
            guard let vm = vm else { return }
            vm.startCardEntrance(variant: variant, reduceMotion: reduceMotion)
            if hasMoreInSequence {
                let stepDuration: TimeInterval = isPreview ? 4.2 : 10.0
                countdown?.start(duration: stepDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
                    guard let vm = vm, !vm.isDismissing else { return }
                    countdown?.stop()
                    vm.triggerCardDismissal(reduceMotion: reduceMotion) {
                        onComplete(item)
                    }
                }
            } else if !isPreview {
                let singleDuration: TimeInterval = (item.kind == "blink" || item.kind == "posture") ? 10.0 : 14.0
                countdown?.start(duration: singleDuration, initialPause: vm.isHovered) { [weak vm, weak countdown] in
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

    // MARK: - 3. Hold-to-Complete Button (Video 3)
    private var heldButtonStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(item.title)
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 272, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .liquidGlassCapsule()

            // Hold-to-complete circular ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 3)
                    .frame(width: 44, height: 44)

                Circle()
                    .trim(from: 0, to: vm.holdProgress)
                    .stroke(Color.teal, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(-90))

                Image(systemName: vm.isHolding ? "hourglass" : "hand.tap.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .frame(width: 44, height: 44)
            .background(Circle().fill(Color.white.opacity(0.12)))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !vm.isHolding {
                            startHold(item: item)
                        }
                    }
                    .onEnded { _ in
                        cancelHold()
                    }
            )
        }
    }

    // MARK: - 4. Combined Multi-Reminder Stack (Video 1)
    private var combinedStackStyle: some View {
        VStack(spacing: 10) {
            ForEach(items) { item in
                Button(action: {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    onComplete(item)
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: item.icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)

                        Text(item.title)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.white)

                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .liquidGlassCapsule()
                }
                .buttonStyle(.plain)
            }

            if items.count > 1 {
                Button(action: {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    onDismissAll()
                }) {
                    Text("Complete All")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 260)
    }

    private func startHold(item: WellnessReminderItem) {
        vm.isHolding = true
        vm.holdProgress = 0.0
        vm.holdTimer?.invalidate()
        let interval = 0.05
        let total = 1.4 // 1.4 seconds to hold

        vm.holdTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak vm] timer in
            guard let vm = vm else {
                timer.invalidate()
                return
            }
            vm.holdProgress += interval / total
            if vm.holdProgress >= 1.0 {
                timer.invalidate()
                vm.isHolding = false
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                onComplete(item)
            }
        }
    }

    private func cancelHold() {
        vm.isHolding = false
        vm.holdProgress = 0.0
        vm.holdTimer?.invalidate()
        vm.holdTimer = nil
    }
}

// MARK: - Standalone Card Surface Component (Previewable Across Variants, Contrast & Backdrops)
public struct WellnessReminderCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let item: WellnessReminderItem
    let character: MascotCharacter
    let variant: WellnessPopupVisualVariant
    let colorTheme: IrisColorTheme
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
        variant: WellnessPopupVisualVariant,
        colorTheme: IrisColorTheme = .biophilicSage,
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
        self.variant = variant
        self.colorTheme = colorTheme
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
        let cornerRadius: CGFloat = 22
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = colorScheme == .dark
        let spec = WellnessPopupCategorySpec.forKind(item.kind)
        let accessory = MascotActionAccessory.forAction(kind: item.kind, character: character)
        let palette = WellnessPopupPalette.resolve(
            kind: item.kind,
            variant: variant,
            colorTheme: colorTheme,
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparencyOverride,
            increaseContrast: increaseContrastOverride
        )
        let lipDepth: CGFloat = variant == .playful ? (isCardPressed ? 1.0 : 3.0) : 0.0
        let borderWidth: CGFloat = increaseContrastOverride ? 1.5 : (variant == .playful ? 1.0 : 0.75)

        ZStack {
            // Playful chunky 3D bottom lip (depresses cleanly on click; zero lip on Classic)
            if variant == .playful {
                shape
                    .fill(palette.accentBevel)
                    .offset(y: lipDepth)
            }

            // Main Translucent Continuous-Corner Card Surface
            ZStack {
                if !reduceTransparencyOverride {
                    VisualEffectBlur(
                        material: variant == .classic ? .hudWindow : .popover,
                        blendingMode: .behindWindow,
                        cornerRadius: cornerRadius,
                        alpha: 1.0
                    )
                    .clipShape(shape)
                }

                shape.fill(palette.surfaceTint)

                if variant == .classic && !reduceTransparencyOverride {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.08 : 0.22),
                                Color.white.opacity(isDark ? 0.01 : 0.03)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [palette.hairlineTop, palette.hairlineBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: borderWidth
                )
            )
            .overlay(
                ZStack {
                    TopCenterRoundedRectPerimeter(cornerRadius: cornerRadius)
                        .stroke(palette.hairlineBottom.opacity(0.32), lineWidth: 1.5)
                        .padding(0.75)

                    TopCenterRoundedRectPerimeter(cornerRadius: cornerRadius)
                        .trim(from: 0, to: CGFloat(max(0.0, min(1.0, countdownProgress))))
                        .stroke(
                            palette.progressTrack,
                            style: StrokeStyle(lineWidth: 1.75, lineCap: .round)
                        )
                        .padding(0.75)
                }
                .allowsHitTesting(false)
            )

            // Card Foreground Content (Grows Cleanly for 1-3 Headline Lines Without Jumps)
            HStack(alignment: .top, spacing: 12) {
                Button(action: onCardTap) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.accentBorder.opacity(variant == .playful ? (isDark ? 0.14 : 0.10) : (isDark ? 0.10 : 0.07)))
                            .frame(width: 40, height: 40)

                        IrisMascotView(
                            size: 32,
                            mood: (isCardPressed || isActionPressed) ? .celebrating : accessory.mascotMood,
                            character: character,
                            actionKind: (isCardPressed || isActionPressed) ? nil : item.kind
                        )
                        .frame(width: 36, height: 36)
                    }
                    .accessibilityHidden(true)
                }
                .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 5) {
                    // Header: One clear accent category label + subtle hover-only mascot caption + optional batch step
                    HStack(alignment: .center, spacing: 5) {
                        Button(action: onCardTap) {
                            HStack(spacing: 4) {
                                Text(spec.categoryLabel)
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .tracking(0.85)
                                    .foregroundColor(palette.categoryInk.color)

                                Text("· \(character.name)")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(palette.secondaryText)
                                    .opacity(isHovered ? 1.0 : 0.0)
                                    .accessibilityHidden(!isHovered)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                        .accessibilityHidden(true)

                        if let badge = deckBadge {
                            Text(badge)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundColor(palette.secondaryText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(palette.secondaryText.opacity(isDark ? 0.16 : 0.10))
                                )
                        }
                    }

                    // Body Headline: cleanly expands from 1 to 3 lines without truncating or moving anchor
                    Button(action: onCardTap) {
                        Text(item.title)
                            .font(.system(size: 13.5, weight: variant == .playful ? .bold : .semibold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                    .accessibilityLabel("\(spec.categoryLabel): \(item.title)")
                    .accessibilityHint("Double-click to complete reminder, or swipe right to dismiss")

                    // Bottom Action Row (>= 28pt hit target, context SF Symbol + clear verb)
                    HStack(spacing: 8) {
                        Button(action: onCardTap) {
                            Color.clear
                                .frame(maxWidth: .infinity, minHeight: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(WellnessCardBodyButtonStyle(onPressedChanged: onCardPressedChanged))
                        .accessibilityHidden(true)

                        Button(action: onActionTap) {
                            HStack(spacing: 5) {
                                Image(systemName: spec.actionSymbol)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(palette.buttonIconInk)
                                Text(spec.actionVerb)
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            }
                        }
                        .buttonStyle(
                            WellnessActionPillButtonStyle(
                                variant: variant,
                                palette: palette,
                                increaseContrast: increaseContrastOverride,
                                onPressedChanged: onActionPressedChanged
                            )
                        )
                        .accessibilityLabel("\(spec.actionVerb), \(spec.categoryLabel.lowercased())")
                        .accessibilityHint(spec.accessibilityHint)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(width: WellnessReminderFloatingView.cardWidth)
        .fixedSize(horizontal: false, vertical: true)
        .withPowBurst(isTriggered: isCompletionTriggered)
        .withPowRipple(isTriggered: isCompletionTriggered)
        .shadow(
            color: palette.shadowColor,
            radius: variant == .playful ? (isHovered ? 13 : 10) : 13,
            x: 0,
            y: variant == .playful ? 5 : 6
        )
        .shadow(
            color: variant == .playful ? palette.accentBorder.opacity(isHovered ? 0.14 : 0.08) : Color.clear,
            radius: variant == .playful ? 10 : 0,
            x: 0,
            y: variant == .playful ? 3 : 0
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Dismiss reminder"), onSwipeDismissAction)
    }
}

#if DEBUG
// MARK: - SwiftUI Previews Across All 5 Types, Playful/Classic, 1- & 3-Line Copy, Dark/Light & Dark/White Backdrops
struct WellnessReminderOverlay_Previews: PreviewProvider {
    private static let darkBackdrop = Color(red: 0.07, green: 0.08, blue: 0.11)
    private static let whiteBackdrop = Color.white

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

    private static func variantColumn(
        variant: WellnessPopupVisualVariant,
        colorScheme: ColorScheme,
        backdrop: Color,
        threeLine: Bool
    ) -> some View {
        VStack(spacing: 14) {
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
        .padding(24)
        .background(backdrop)
        .preferredColorScheme(colorScheme)
    }

    private static func dualBackdropShowcase(
        variant: WellnessPopupVisualVariant,
        colorScheme: ColorScheme,
        threeLine: Bool
    ) -> some View {
        HStack(spacing: 16) {
            variantColumn(variant: variant, colorScheme: colorScheme, backdrop: darkBackdrop, threeLine: threeLine)
            variantColumn(variant: variant, colorScheme: colorScheme, backdrop: whiteBackdrop, threeLine: threeLine)
        }
        .preferredColorScheme(colorScheme)
    }

    static var previews: some View {
        Group {
            dualBackdropShowcase(variant: .playful, colorScheme: .dark, threeLine: false)
                .previewDisplayName("Playful · Dark · 1-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .playful, colorScheme: .dark, threeLine: true)
                .previewDisplayName("Playful · Dark · 3-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .playful, colorScheme: .light, threeLine: false)
                .previewDisplayName("Playful · Light · 1-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .playful, colorScheme: .light, threeLine: true)
                .previewDisplayName("Playful · Light · 3-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .classic, colorScheme: .dark, threeLine: false)
                .previewDisplayName("Classic · Dark · 1-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .classic, colorScheme: .dark, threeLine: true)
                .previewDisplayName("Classic · Dark · 3-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .classic, colorScheme: .light, threeLine: false)
                .previewDisplayName("Classic · Light · 1-Line (Dark & White Backdrops)")

            dualBackdropShowcase(variant: .classic, colorScheme: .light, threeLine: true)
                .previewDisplayName("Classic · Light · 3-Line (Dark & White Backdrops)")
        }
    }
}
#endif
