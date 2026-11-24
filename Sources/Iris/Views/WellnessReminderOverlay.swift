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

final class WellnessReminderViewModel: ObservableObject {
    @Published var holdProgress: Double = 0.0
    @Published var isHolding: Bool = false
    @Published var orbWobble: CGFloat = 0.0
    @Published var orbScale: CGFloat = 0.0
    @Published var orbOpacity: Double = 0.0
    @Published var pillScale: CGFloat = 0.0
    @Published var pillOpacity: Double = 0.0
    @Published var isBlinking: Bool = false
    @Published var postureOffset: CGFloat = 0.0
    @Published var isCompletedTriggered: Bool = false

    // Multi-Stage Physics Pill Properties
    @Published var entranceScale: CGFloat = 0.0
    @Published var morphProgress: CGFloat = 0.0 // 0.0 = circle, 1.0 = full pill
    @Published var contentOpacity: Double = 0.0
    @Published var checkmarkScale: CGFloat = 0.0
    @Published var exitScale: CGFloat = 1.0
    @Published var exitOpacity: Double = 1.0
    @Published var isDismissing: Bool = false

    // Playful Animation Properties
    @Published var playfulYOffset: CGFloat = -24.0
    @Published var playfulScale: CGFloat = 0.5
    @Published var playfulRotation: Double = -5.0
    @Published var playfulBobOffset: CGFloat = 0.0
    @Published var isPlayfulHovered: Bool = false
    @Published var isPlayfulPressed: Bool = false
    @Published var playfulMascotMood: MascotMood = .encouraging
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

    func startPillPhysicsSequence(autoDismissDelay: TimeInterval? = nil, onAutoDismiss: (() -> Void)? = nil) {
        entranceScale = 0.0
        morphProgress = 0.0
        contentOpacity = 0.0
        checkmarkScale = 0.0
        exitScale = 1.0
        exitOpacity = 1.0
        isDismissing = false
        autoDismissWorkItem?.cancel()

        // 1. First bouncy circle appears with spring physics & overshoot
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in
            guard let self = self, !self.isDismissing else { return }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.54)) {
                self.entranceScale = 1.0
            }
        }

        // 2. Then expands smoothly into pill shape strictly from center outward to left and right
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) { [weak self] in
            guard let self = self, !self.isDismissing else { return }
            withAnimation(.spring(response: 0.46, dampingFraction: 0.68)) {
                self.morphProgress = 1.0
            }
            withAnimation(.easeOut(duration: 0.22).delay(0.08)) {
                self.contentOpacity = 1.0
            }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.62).delay(0.14)) {
                self.checkmarkScale = 1.0
            }
        }

        // 3. Auto-dismiss after holding
        if let delay = autoDismissDelay {
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self, !self.isDismissing else { return }
                self.triggerPhysicsDismissal {
                    onAutoDismiss?()
                }
            }
            self.autoDismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }

    func triggerPhysicsDismissal(completion: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        autoDismissWorkItem?.cancel()

        // Contracts horizontally back to circle at exact center
        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            contentOpacity = 0.0
            checkmarkScale = 0.0
            morphProgress = 0.0
        }

        // Circle vanishes with elastic pop out
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            guard let self = self else { return }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.64)) {
                self.exitScale = 0.0
                self.exitOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                completion()
            }
        }
    }

    // MARK: - Playful Mascot Bounce Animation Sequences
    func startPlayfulAnimationSequence(autoDismissDelay: TimeInterval? = nil, reduceMotion: Bool, onAutoDismiss: (() -> Void)? = nil) {
        autoDismissWorkItem?.cancel()
        isDismissing = false
        isPlayfulPressed = false
        playfulMascotMood = .encouraging

        if reduceMotion {
            playfulYOffset = 0
            playfulScale = 1.0
            playfulRotation = 0
            exitOpacity = 1.0
        } else {
            playfulYOffset = -22
            playfulScale = 0.65
            playfulRotation = -4.5
            exitOpacity = 1.0

            // 1. Playful drop down with spring overshoot & bounce
            withAnimation(.spring(response: 0.38, dampingFraction: 0.54)) {
                self.playfulYOffset = 0
                self.playfulScale = 1.0
                self.playfulRotation = 1.5
            }

            // 2. Settle angle to 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
                guard let self = self, !self.isDismissing else { return }
                withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                    self.playfulRotation = 0.0
                }
            }

            // 3. Alive breathing bobbing loop
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
                guard let self = self, !self.isDismissing else { return }
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                    self.playfulBobOffset = -3.0
                }
            }
        }

        if let delay = autoDismissDelay {
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self, !self.isDismissing else { return }
                self.triggerPlayfulDismissal(reduceMotion: reduceMotion) {
                    onAutoDismiss?()
                }
            }
            self.autoDismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }

    func triggerPlayfulClick(reduceMotion: Bool, completion: @escaping () -> Void) {
        guard !isDismissing else { return }
        isPlayfulPressed = true
        playfulMascotMood = .celebrating
        triggerCompletionBurst()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
            self?.triggerPlayfulDismissal(reduceMotion: reduceMotion, completion: completion)
        }
    }

    func triggerPlayfulDismissal(reduceMotion: Bool, completion: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        autoDismissWorkItem?.cancel()

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                self.exitOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { completion() }
        } else {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.65)) {
                self.playfulScale = 0.0
                self.playfulYOffset = -12
                self.exitOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { completion() }
        }
    }
}

// MARK: - Animated Blinking Eyelashes Vector View (Matches Video 1)
struct BlinkingEyeView: View {
    let isBlinking: Bool

    var body: some View {
        HStack(spacing: 8) {
            singleEye
            singleEye
        }
    }

    private var singleEye: some View {
        ZStack {
            if isBlinking {
                // Closed eyelid arc with cute eyelashes
                Path { path in
                    path.move(to: CGPoint(x: 2, y: 10))
                    path.addQuadCurve(to: CGPoint(x: 18, y: 10), control: CGPoint(x: 10, y: 15))
                    path.move(to: CGPoint(x: 6, y: 13))
                    path.addLine(to: CGPoint(x: 4, y: 17))
                    path.move(to: CGPoint(x: 10, y: 14))
                    path.addLine(to: CGPoint(x: 10, y: 19))
                    path.move(to: CGPoint(x: 14, y: 13))
                    path.addLine(to: CGPoint(x: 16, y: 17))
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 20, height: 20)
            } else {
                // Open stylized eye with eyelid curves
                Path { path in
                    path.move(to: CGPoint(x: 2, y: 10))
                    path.addQuadCurve(to: CGPoint(x: 18, y: 10), control: CGPoint(x: 10, y: 4))
                    path.addQuadCurve(to: CGPoint(x: 2, y: 10), control: CGPoint(x: 10, y: 16))
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .overlay(
                    Circle()
                        .fill(Color.white)
                        .frame(width: 5, height: 5)
                )
                .frame(width: 20, height: 20)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isBlinking)
    }
}

public struct WellnessReminderFloatingView: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = WellnessReminderViewModel()

    let items: [WellnessReminderItem]
    let isPreview: Bool
    let onComplete: (WellnessReminderItem) -> Void
    let onDismissAll: () -> Void

    public init(
        items: [WellnessReminderItem],
        isPreview: Bool = false,
        onComplete: @escaping (WellnessReminderItem) -> Void,
        onDismissAll: @escaping () -> Void
    ) {
        self.items = items
        self.isPreview = isPreview
        self.onComplete = onComplete
        self.onDismissAll = onDismissAll
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    public var body: some View {
        ZStack {
            switch settings.reminderAnimation {
            case "orb":
                centerExpandingOrbStyle
            case "held":
                heldButtonStyle
            case "combined":
                combinedStackStyle
            case "playful":
                playfulMascotBounceStyle
            case "pill":
                liquidGlassPillStyle
            default:
                if settings.uiStyle == .playful {
                    playfulMascotBounceStyle
                } else {
                    liquidGlassPillStyle
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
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

            // Blinking eyes animation sequence with safe weak references
            if item.kind == "blink" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak vm] in
                    vm?.isBlinking = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak vm] in
                    vm?.isBlinking = false
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak vm] in
                    vm?.isBlinking = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.1) { [weak vm] in
                    vm?.isBlinking = false
                }
            } else if item.kind == "posture" {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    vm.postureOffset = -8.0
                }
            }

            // Auto-collapse and dismiss after 2.9 seconds via cancellable work item
            let workItem = DispatchWorkItem { [weak vm] in
                guard let vm = vm else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    vm.orbScale = 0.0
                    vm.orbOpacity = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onDismissAll()
                }
            }
            vm.autoDismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.9, execute: workItem)
        }
        .onDisappear {
            vm.autoDismissWorkItem?.cancel()
        }
    }

    // MARK: - 1. Liquid Glass Pill (Physics Morph: Bouncy Circle -> Expands Symmetrically to Pill -> Disappears)
    private var liquidGlassPillStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let circleSize: CGFloat = 52
        let titleLength = CGFloat(item.title.count)
        let targetPillWidth = max(200, min(300, titleLength * 8.5 + 64))
        let currentPillWidth = circleSize + (targetPillWidth - circleSize) * vm.morphProgress

        // Mathematically anchored offsets:
        // At morphProgress = 0: icon is at 0 (exact center of 52x52 circle)
        // At morphProgress = 1: icon glides smoothly towards the left dome (-targetPillWidth/2 + 28)
        let targetIconOffset = -targetPillWidth / 2 + 28
        let currentIconOffset = targetIconOffset * vm.morphProgress

        return Button(action: {
            vm.triggerCompletionBurst()
            if settings.uiStyle == .playful {
                AudioPlayerService.shared.playPlayfulCelebration()
                HapticFeedbackService.shared.buttonTap()
            } else {
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
            }
            vm.triggerPhysicsDismissal {
                onComplete(item)
            }
        }) {
            ZStack {
                // 1. Native macOS hardware glass blur with rich refractive liquid glass
                VisualEffectBlur(material: .popover, blendingMode: .behindWindow, alpha: 0.95)
                    .clipShape(Capsule())

                // 2. Adaptive solidness backing: dark charcoal glass body (gives balanced physical body & solidness)
                Capsule()
                    .fill(Color(red: 0.13, green: 0.13, blue: 0.15).opacity(0.38))

                // 3. Subtle specular ambient light reflection across top
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.14),
                                Color.white.opacity(0.02)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // 4. Specular crisp translucent glass border (pure white gradient with subtle highlight)
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.48),
                                Color.white.opacity(0.14),
                                Color.white.opacity(0.26)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )

                // 1. Icon: centered when circle (offset=0), glides left as pill widens
                ZStack {
                    if item.kind == "water" {
                        LottieView(name: "water", speed: 1.0)
                            .frame(width: 28, height: 28)
                    } else if item.kind == "blink" {
                        LottieView(name: "blink", speed: 1.2)
                            .frame(width: 28, height: 28)
                    } else if item.kind == "posture" {
                        LottieView(name: "posture", speed: 1.0)
                            .frame(width: 28, height: 28)
                    } else if item.kind == "stretch" {
                        Image(systemName: "figure.stand")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(PlayfulColor.coral)
                    } else if item.kind == "breath" {
                        Image(systemName: "wind")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(PlayfulColor.grape)
                    } else {
                        Image(systemName: item.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 36, height: 36)
                .offset(x: currentIconOffset)

                // 2. Title Text: smoothly reveals as capsule widens (clean, without tick icon)
                if vm.morphProgress > 0.08 {
                    Text(item.title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .opacity(vm.contentOpacity)
                        .offset(x: (1.0 - vm.contentOpacity) * -8)
                        .padding(.leading, 46)
                        .padding(.trailing, 22)
                }
            }
            .frame(width: currentPillWidth, height: circleSize)
            .clipShape(Capsule())
            .withPowBurst(isTriggered: vm.isCompletedTriggered)
            .withPowRipple(isTriggered: vm.isCompletedTriggered)
            .satisfyingPopOnHover()
        }
        .buttonStyle(.plain)
        .scaleEffect(vm.entranceScale * vm.exitScale, anchor: .center)
        .opacity(vm.exitOpacity)
        .shadow(color: Color.black.opacity(0.28), radius: 18, x: 0, y: 7)
        .onAppear {
            let autoDismiss: TimeInterval? = isPreview ? 60.0 : ((item.kind == "blink" || item.kind == "posture") ? 10.0 : 14.0)
            vm.startPillPhysicsSequence(autoDismissDelay: autoDismiss) {
                onDismissAll()
            }
        }
    }

    // MARK: - Playful Mascot Bounce Style (Tactile 3D Pill & Unified Multi-Stack)
    @ViewBuilder
    private var playfulMascotBounceStyle: some View {
        if items.count > 1 {
            playfulMascotStackView
        } else {
            singlePlayfulMascotPill
        }
    }

    private var playfulMascotStackView: some View {
        let effectiveCharacter = items.first?.character ?? settings.activeMascot

        return VStack(spacing: 8) {
            // Header: Mascot Avatar + Title + Dismiss Button
            HStack(spacing: 8) {
                IrisMascotView(
                    size: 26,
                    mood: .encouraging,
                    character: effectiveCharacter
                )
                .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(effectiveCharacter.title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(isDark ? .white : PlayfulColor.slateBase)

                        Text("ALL 5 POPUPS")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(0.8)
                            .foregroundColor(PlayfulColor.mintGreen)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(PlayfulColor.mintGreen.opacity(0.18)))
                    }

                    Text("Posture, Water, Blink, Stretch, and Breath")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {
                    HapticFeedbackService.shared.buttonTap()
                    onDismissAll()
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                        Text("Dismiss")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)
            .padding(.bottom, 2)

            // Stack of all 5 Popups
            VStack(spacing: 6) {
                ForEach(items) { item in
                    playfulMascotStackRow(item: item, character: item.character ?? effectiveCharacter)
                }
            }
        }
        .padding(12)
        .frame(width: 440)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    isDark
                        ? Color(red: 0.14, green: 0.15, blue: 0.19).opacity(0.96)
                        : Color.white.opacity(0.96)
                )
                .shadow(color: Color.black.opacity(0.35), radius: 24, x: 0, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.25 : 0.6),
                            Color.white.opacity(isDark ? 0.08 : 0.2)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .offset(y: vm.isPlayfulHovered ? -2 : 0)
        .scaleEffect(reduceMotion ? 1.0 : vm.playfulScale, anchor: .center)
        .opacity(vm.exitOpacity)
        .onAppear {
            let autoDismiss: TimeInterval = isPreview ? 60.0 : 18.0
            vm.startPlayfulAnimationSequence(autoDismissDelay: autoDismiss, reduceMotion: reduceMotion) {
                onDismissAll()
            }
        }
        .onDisappear {
            vm.cancelAutoDismiss()
        }
    }

    private func playfulMascotStackRow(item: WellnessReminderItem, character: MascotCharacter) -> some View {
        let accessory = MascotActionAccessory.forAction(kind: item.kind, character: character)

        return Button(action: {
            AudioPlayerService.shared.playPlayfulCelebration()
            HapticFeedbackService.shared.buttonTap()
            onComplete(item)
        }) {
            HStack(spacing: 10) {
                // Action Emoji Badge with 3D tactile bevel
                ZStack {
                    Circle()
                        .fill(accessory.accentBevel)
                        .frame(width: 28, height: 28)
                        .offset(y: 1.2)
                    Circle()
                        .fill(accessory.accentFill)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle().strokeBorder(Color.white.opacity(0.8), lineWidth: 1.2)
                        )
                    Text(accessory.emoji)
                        .font(.system(size: 14))
                }

                // Text Content
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(accessory.badgeTitle)
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .tracking(1.0)
                            .foregroundColor(accessory.accentFill)
                    }

                    Text(item.title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(isDark ? .white : PlayfulColor.slateBase)
                        .lineLimit(1)
                }

                Spacer()

                // 3D Tactile Checkmark Button
                ZStack {
                    Circle()
                        .fill(accessory.accentBevel)
                        .frame(width: 26, height: 26)
                        .offset(y: 1.2)
                    Circle()
                        .fill(accessory.accentFill)
                        .frame(width: 26, height: 26)
                        .overlay(
                            Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: 1.0)
                        )
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                isDark ? Color(red: 0.18, green: 0.19, blue: 0.24) : Color.white,
                                isDark ? Color(red: 0.13, green: 0.14, blue: 0.18) : Color(red: 0.95, green: 0.96, blue: 0.98)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        accessory.accentFill.opacity(0.4),
                        lineWidth: 1.2
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var singlePlayfulMascotPill: some View {
        let item = items.first ?? WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink")
        let effectiveCharacter = item.character ?? settings.activeMascot
        let accessory = MascotActionAccessory.forAction(kind: item.kind, character: effectiveCharacter)

        let depth: CGFloat = vm.isPlayfulPressed ? 1.0 : 4.0
        let currentY = (vm.isPlayfulPressed ? 3.0 : (vm.isPlayfulHovered ? -2.0 : 0.0)) + (reduceMotion ? 0 : vm.playfulBobOffset)

        return Button(action: {
            AudioPlayerService.shared.playPlayfulCelebration()
            HapticFeedbackService.shared.buttonTap()
            vm.triggerPlayfulClick(reduceMotion: reduceMotion) {
                onComplete(item)
            }
        }) {
            ZStack {
                // 1. Bottom 3D Bevel Extrusion
                Capsule()
                    .fill(accessory.accentBevel)
                    .offset(y: depth)

                // 2. Main Pill Face with Adaptive Background & Saturated Rim
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                isDark ? Color(red: 0.16, green: 0.17, blue: 0.22) : Color.white,
                                isDark ? Color(red: 0.11, green: 0.12, blue: 0.15) : Color(red: 0.94, green: 0.96, blue: 0.98)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        accessory.accentFill.opacity(0.95),
                                        accessory.accentFill.opacity(0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2.0
                            )
                    )

                // 3. Content: Mascot with Action Accessory Badge + Themed Action Header + 3D Checkmark Action
                HStack(spacing: 12) {
                    // Mascot with Custom Action Emoji Accessory Badge
                    ZStack(alignment: .bottomTrailing) {
                        IrisMascotView(
                            size: 36,
                            mood: vm.isPlayfulPressed ? .celebrating : accessory.mascotMood,
                            character: effectiveCharacter
                        )
                        .frame(width: 44, height: 44)

                        // Action Emoji Badge with 3D tactile bevel
                        ZStack {
                            Circle()
                                .fill(accessory.accentBevel)
                                .frame(width: 20, height: 20)
                                .offset(y: 1.0)

                            Circle()
                                .fill(accessory.accentFill)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.2)
                                )

                            Text(accessory.emoji)
                                .font(.system(size: 11))
                        }
                        .offset(x: 3, y: 3)
                    }
                    .padding(.leading, 6)

                    // Text Content: Custom Emoji + Badge Title + Reminder Action Title
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(accessory.emoji)
                                .font(.system(size: 11))

                            Text(accessory.badgeTitle)
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .tracking(1.2)
                                .foregroundColor(accessory.accentFill)
                        }

                        Text(item.title)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(isDark ? .white : PlayfulColor.slateBase)
                            .lineLimit(1)
                    }

                    // 3D Tactile Checkmark Button
                    ZStack {
                        Circle()
                            .fill(accessory.accentBevel)
                            .frame(width: 28, height: 28)
                            .offset(y: 1.5)

                        Circle()
                            .fill(accessory.accentFill)
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.6), lineWidth: 1.2)
                            )

                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .black))
                            .foregroundColor(.white)
                    }
                    .padding(.trailing, 10)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 6)
            }
            .fixedSize()
            .withPowBurst(isTriggered: vm.isCompletedTriggered)
            .withPowRipple(isTriggered: vm.isCompletedTriggered)
        }
        .buttonStyle(.plain)
        .offset(y: currentY)
        .rotationEffect(.degrees(reduceMotion ? 0 : vm.playfulRotation + (vm.isPlayfulHovered ? -1.5 : 0)))
        .scaleEffect(reduceMotion ? 1.0 : (vm.playfulScale * (vm.isPlayfulHovered ? 1.03 : 1.0)), anchor: .center)
        .opacity(vm.exitOpacity)
        .shadow(
            color: accessory.accentFill.opacity(vm.isPlayfulHovered ? 0.32 : 0.16),
            radius: vm.isPlayfulHovered ? 22 : 14,
            x: 0,
            y: vm.isPlayfulHovered ? 6 : 3
        )
        .shadow(
            color: accessory.accentFill.opacity(vm.isPlayfulHovered ? 0.22 : 0.10),
            radius: vm.isPlayfulHovered ? 8 : 4,
            x: 0,
            y: vm.isPlayfulHovered ? 3 : 1
        )
        .onHover { hovering in
            withAnimation(.spring(response: 0.24, dampingFraction: 0.65)) {
                vm.isPlayfulHovered = hovering
            }
            if hovering {
                HapticFeedbackService.shared.buttonTap()
            }
        }
        .onAppear {
            let autoDismiss: TimeInterval? = isPreview ? 60.0 : ((item.kind == "blink" || item.kind == "posture") ? 10.0 : 14.0)
            vm.startPlayfulAnimationSequence(autoDismissDelay: autoDismiss, reduceMotion: reduceMotion) {
                onDismissAll()
            }
        }
        .onDisappear {
            vm.cancelAutoDismiss()
        }
    }

    // MARK: - 2. Glowing Glass Orb (Iris GlassOrb)
    private var glassOrbStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return VStack(spacing: 12) {
            // Wobbling Refractive Glass Orb
            ZStack {
                // Outer Chromatic Ripple Glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.teal.opacity(0.4), Color.purple.opacity(0.2), Color.clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: 55
                        )
                    )
                    .frame(width: 90, height: 90)
                    .scaleEffect(1.0 + (sin(vm.orbWobble * 3) * 0.08))

                // Glass Sphere Surface
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.7), Color.teal.opacity(0.4), Color.purple.opacity(0.5)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(color: Color.teal.opacity(0.4), radius: 12, x: 0, y: 4)

                // Specular Light Glint
                Circle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: 14, height: 10)
                    .offset(x: -14, y: -16)
                    .blur(radius: 1)

                // Center Icon
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    vm.orbWobble = 1.0
                }
            }

            // Expandable Text Label
            Button(action: {
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                onComplete(item)
            }) {
                Text(item.title)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .liquidGlassCapsule()
            }
            .buttonStyle(.plain)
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
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 20)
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
        .frame(width: 300)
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
