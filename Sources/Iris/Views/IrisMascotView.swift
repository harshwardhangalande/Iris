import SwiftUI
import AppKit

public enum MascotMood: Equatable {
    case idle
    case encouraging
    case celebrating
    case sleepy
}

public final class MascotViewModel: ObservableObject {
    @Published public var isBlinking: Bool = false
    @Published public var isLeftEyeClosed: Bool = false
    @Published public var isRightEyeClosed: Bool = false
    @Published public var bounceOffset: CGFloat = 0.0
    @Published public var pupilOffset: CGSize = .zero
    @Published public var wingAngle: Double = 0.0
    @Published public var sproutScale: CGFloat = 1.0
    @Published public var sproutBloom: Bool = false

    // Articulated emote pose channels
    @Published public var leftLimbAngle: Double = 0.0
    @Published public var rightLimbAngle: Double = 0.0
    @Published public var leftLimbOffsetY: CGFloat = 0.0
    @Published public var rightLimbOffsetY: CGFloat = 0.0
    @Published public var headTiltAngle: Double = 0.0
    @Published public var headYawOffset: CGFloat = 0.0
    @Published public var bodyTiltAngle: Double = 0.0
    @Published public var bodyOffset: CGSize = .zero
    @Published public var bodyScale: CGSize = CGSize(width: 1.0, height: 1.0)
    @Published public var bellyPulseScale: CGFloat = 1.0
    @Published public var eyeSquishY: CGFloat = 0.0

    // Micro emote prop channels
    @Published public var propWaterOpacity: Double = 0.0
    @Published public var propWaterDropY: CGFloat = -0.35
    @Published public var propWaterScale: CGFloat = 1.0
    @Published public var propBreathOpacity: Double = 0.0
    @Published public var propBreathScale: CGFloat = 0.65
    @Published public var propSparkOpacity: Double = 0.0
    @Published public var propSparkOffsetY: CGFloat = 0.0

    private var blinkTimer: Timer?
    private var lookTimer: Timer?
    private var emoteLoopTimer: Timer?
    private var blinkResetWorkItem: DispatchWorkItem?
    private var pendingWorkItems: [DispatchWorkItem] = []
    private var isPointerHovering: Bool = false

    deinit {
        stopAnimations()
    }

    public func resetPose(animated: Bool = true) {
        let updates = {
            self.isLeftEyeClosed = false
            self.isRightEyeClosed = false
            self.bounceOffset = 0.0
            self.pupilOffset = .zero
            self.wingAngle = 0.0
            self.leftLimbAngle = 0.0
            self.rightLimbAngle = 0.0
            self.leftLimbOffsetY = 0.0
            self.rightLimbOffsetY = 0.0
            self.headTiltAngle = 0.0
            self.headYawOffset = 0.0
            self.bodyTiltAngle = 0.0
            self.bodyOffset = .zero
            self.bodyScale = CGSize(width: 1.0, height: 1.0)
            self.bellyPulseScale = 1.0
            self.eyeSquishY = 0.0
            self.propWaterOpacity = 0.0
            self.propWaterDropY = -0.35
            self.propWaterScale = 1.0
            self.propBreathOpacity = 0.0
            self.propBreathScale = 0.65
            self.propSparkOpacity = 0.0
            self.propSparkOffsetY = 0.0
        }
        if animated {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { updates() }
        } else {
            updates()
        }
    }

    public func startAnimations(
        size: CGFloat,
        character: MascotCharacter,
        actionKind: String?,
        getMood: @escaping () -> MascotMood,
        reduceMotion: Bool
    ) {
        stopAnimations()
        resetPose(animated: false)
        guard !reduceMotion else { return }

        if let kind = actionKind {
            let sequence = MascotEmoteCatalog.sequence(character: character, kind: kind)
            if !sequence.keyframes.isEmpty {
                playEmoteSequence(sequence, size: size)
                emoteLoopTimer = Timer.scheduledTimer(withTimeInterval: sequence.loopDuration, repeats: true) { [weak self] _ in
                    self?.playEmoteSequence(sequence, size: size)
                }
                return
            }
        }

        scheduleNextBlink(getMood: getMood)

        lookTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let currentMood = getMood()
            if currentMood == .encouraging {
                guard !self.isPointerHovering else { return }
                let randomX = CGFloat.random(in: -size * 0.08...size * 0.08)
                let randomY = CGFloat.random(in: -size * 0.04...size * 0.04)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    self.pupilOffset = CGSize(width: randomX, height: randomY)
                }
            } else if currentMood == .celebrating {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.48)) {
                    self.bounceOffset = -min(10, max(5, size * 0.14))
                    self.bodyScale = CGSize(width: 1.07, height: 0.94)
                    self.leftLimbAngle = 30.0
                    self.rightLimbAngle = -30.0
                    self.sproutBloom = true
                }
                self.scheduleWork(after: 0.24) { [weak self] in
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.65)) {
                        self?.bounceOffset = 0
                        self?.bodyScale = CGSize(width: 1.0, height: 1.0)
                        self?.leftLimbAngle = 0.0
                        self?.rightLimbAngle = 0.0
                    }
                }
            } else {
                guard !self.isPointerHovering else { return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    self.pupilOffset = .zero
                    self.bounceOffset = 0
                    self.leftLimbAngle = 0.0
                    self.rightLimbAngle = 0.0
                    self.sproutBloom = false
                }
            }
        }
    }

    public func updatePointerGaze(location: CGPoint?, size: CGFloat, allowBodyTilt: Bool, reduceMotion: Bool) {
        guard !reduceMotion else { return }
        guard let point = location else {
            isPointerHovering = false
            withAnimation(.spring(response: 0.34, dampingFraction: 0.75)) {
                pupilOffset = .zero
                if allowBodyTilt { bodyTiltAngle = 0 }
            }
            return
        }
        isPointerHovering = true
        let frameSpan = max(1.0, size * 1.3)
        let normX = max(-1.0, min(1.0, ((point.x / frameSpan) - 0.5) * 2.0))
        let normY = max(-1.0, min(1.0, ((point.y / frameSpan) - 0.5) * 2.0))
        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.82)) {
            pupilOffset = CGSize(width: normX * size * 0.085, height: normY * size * 0.045)
            if allowBodyTilt {
                bodyTiltAngle = Double(normX) * 3.5
            }
        }
    }

    private func playEmoteSequence(_ sequence: EmoteSequence, size: CGFloat) {
        cancelPendingWork()
        for step in sequence.keyframes {
            scheduleWork(after: step.delay) { [weak self] in
                guard let self = self else { return }
                withAnimation(.spring(response: step.duration, dampingFraction: step.damping)) {
                    step.apply(self, size)
                }
            }
        }
    }

    private func scheduleWork(after delay: TimeInterval, block: @escaping () -> Void) {
        let item = DispatchWorkItem(block: block)
        pendingWorkItems.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func cancelPendingWork() {
        for item in pendingWorkItems {
            item.cancel()
        }
        pendingWorkItems.removeAll()
    }

    private func scheduleNextBlink(getMood: @escaping () -> MascotMood) {
        blinkTimer?.invalidate()
        blinkResetWorkItem?.cancel()
        let interval = Double.random(in: 3.2...5.8)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            let currentMood = getMood()
            guard currentMood != .celebrating && currentMood != .sleepy else {
                self.scheduleNextBlink(getMood: getMood)
                return
            }
            withAnimation(.easeInOut(duration: 0.08)) {
                self.isBlinking = true
            }
            let resetItem = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                withAnimation(.easeInOut(duration: 0.08)) {
                    self.isBlinking = false
                }
                self.scheduleNextBlink(getMood: getMood)
            }
            self.blinkResetWorkItem = resetItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: resetItem)
        }
    }

    public func stopAnimations() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        blinkResetWorkItem?.cancel()
        blinkResetWorkItem = nil
        lookTimer?.invalidate()
        lookTimer = nil
        emoteLoopTimer?.invalidate()
        emoteLoopTimer = nil
        cancelPendingWork()
    }
}

public struct IrisMascotView: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = MascotViewModel()

    let size: CGFloat
    var forcedMood: MascotMood?
    var forcedCharacter: MascotCharacter?
    var actionKind: String?
    var isAnimationActive: Bool

    public init(
        size: CGFloat = 88,
        mood: MascotMood? = nil,
        character: MascotCharacter? = nil,
        actionKind: String? = nil,
        isAnimationActive: Bool = true
    ) {
        self.size = size
        self.forcedMood = mood
        self.forcedCharacter = character
        self.actionKind = actionKind
        self.isAnimationActive = isAnimationActive
    }

    private var activeCharacter: MascotCharacter {
        forcedCharacter ?? settings.activeMascot
    }

    private var currentMood: MascotMood {
        forcedMood ?? .idle
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    private var hasEmote: Bool {
        actionKind != nil
    }

    public var body: some View {
        ZStack {
            // Ambient Halo Glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [glowColor.opacity(0.35), glowColor.opacity(0.0)],
                        center: .center,
                        startRadius: size * 0.2,
                        endRadius: size * 0.65
                    )
                )
                .frame(width: size * 1.3, height: size * 1.3)

            // Calming Breath Aura Ring (when breathing emote runs)
            if vm.propBreathOpacity > 0.01 {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [PlayfulColor.grape.opacity(0.85), PlayfulColor.mintGreen.opacity(0.6)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: max(1.5, size * 0.035)
                    )
                    .frame(width: size * 1.05, height: size * 1.05)
                    .scaleEffect(vm.propBreathScale)
                    .opacity(vm.propBreathOpacity)
            }

            // Dynamic Mascot Character Body
            Group {
                switch activeCharacter {
                case .ollie:
                    ollieCharacterBody
                case .pip:
                    pipCharacterBody
                case .koa:
                    koaCharacterBody
                case .barnaby:
                    barnabyCharacterBody
                case .finley:
                    finleyCharacterBody
                }
            }
            .scaleEffect(x: reduceMotion ? 1.0 : vm.bodyScale.width, y: reduceMotion ? 1.0 : vm.bodyScale.height, anchor: .bottom)
            .rotationEffect(.degrees(reduceMotion ? 0.0 : vm.bodyTiltAngle))
            .offset(
                x: reduceMotion ? 0.0 : vm.bodyOffset.width,
                y: reduceMotion ? 0.0 : (vm.bounceOffset + vm.bodyOffset.height)
            )

            // Animated Emote Props (droplets / sparkles)
            emotePropOverlay

            // State Overlays (Stars / Zzz) when not playing custom action emote
            if !hasEmote && currentMood == .celebrating {
                celebrationDecorations
            } else if !hasEmote && currentMood == .sleepy {
                sleepyDecorations
            }
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .onContinuousHover(coordinateSpace: .local) { phase in
            guard isAnimationActive else { return }
            switch phase {
            case .active(let location):
                vm.updatePointerGaze(location: location, size: size, allowBodyTilt: !hasEmote, reduceMotion: reduceMotion)
            case .ended:
                vm.updatePointerGaze(location: nil, size: size, allowBodyTilt: !hasEmote, reduceMotion: reduceMotion)
            }
        }
        .onAppear {
            syncAnimationLifecycle()
        }
        .onDisappear {
            vm.stopAnimations()
        }
        .onChange(of: isAnimationActive) { _ in
            syncAnimationLifecycle()
        }
        .onChange(of: activeCharacter) { _ in
            syncAnimationLifecycle()
        }
        .onChange(of: actionKind) { _ in
            syncAnimationLifecycle()
        }
        .onChange(of: currentMood) { _ in
            if actionKind == nil {
                syncAnimationLifecycle()
            }
        }
    }

    private func syncAnimationLifecycle() {
        if isAnimationActive {
            vm.startAnimations(size: size, character: activeCharacter, actionKind: actionKind, getMood: { self.currentMood }, reduceMotion: reduceMotion)
        } else {
            vm.stopAnimations()
            vm.resetPose(animated: false)
        }
    }

    @ViewBuilder
    private var emotePropOverlay: some View {
        if vm.propWaterOpacity > 0.01 {
            Image(systemName: activeCharacter == .finley ? "bubbles.and.sparkles.fill" : "drop.fill")
                .font(.system(size: max(8, size * 0.24), weight: .bold))
                .foregroundColor(PlayfulColor.skyBlue)
                .shadow(color: PlayfulColor.skyBlue.opacity(0.6), radius: 3)
                .scaleEffect(vm.propWaterScale)
                .offset(x: activeCharacter == .ollie ? size * 0.24 : 0, y: vm.propWaterDropY * size)
                .opacity(vm.propWaterOpacity)
        }

        if vm.propSparkOpacity > 0.01 {
            ZStack {
                Image(systemName: "sparkle")
                    .font(.system(size: max(7, size * 0.19), weight: .bold))
                    .foregroundColor(actionKind == "posture" ? PlayfulColor.mintGreen : PlayfulColor.sunflower)
                    .offset(x: -size * 0.44, y: (-0.36 + vm.propSparkOffsetY) * size)

                Image(systemName: "sparkle")
                    .font(.system(size: max(6, size * 0.16), weight: .bold))
                    .foregroundColor(actionKind == "stretch" ? PlayfulColor.coral : PlayfulColor.skyBlue)
                    .offset(x: size * 0.44, y: (-0.34 + vm.propSparkOffsetY) * size)
            }
            .opacity(vm.propSparkOpacity)
        }
    }

    private var glowColor: Color {
        switch activeCharacter {
        case .ollie:
            return PlayfulColor.sunflower
        case .pip:
            return PlayfulColor.mintGreen
        case .koa:
            return Color(red: 0.58, green: 0.72, blue: 0.88)
        case .barnaby:
            return Color(red: 1.0, green: 0.62, blue: 0.74)
        case .finley:
            return Color(red: 0.28, green: 0.76, blue: 0.86)
        }
    }

    private func isEyeClosed(isLeft: Bool) -> Bool {
        if vm.isBlinking { return true }
        if isLeft && vm.isLeftEyeClosed { return true }
        if !isLeft && vm.isRightEyeClosed { return true }
        return !hasEmote && currentMood == .sleepy
    }

    private var shouldShowStarEyes: Bool {
        !hasEmote && currentMood == .celebrating
    }

    // =========================================================================
    // MARK: - 1. PIP: The Tree Frog (Moist Eyes, Hydration & Blinking)
    // =========================================================================
    private var pipCharacterBody: some View {
        ZStack {
            // Golden Suction-Cup Feet at the bottom
            HStack(spacing: size * 0.44) {
                HStack(spacing: 3) {
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                }
                .rotationEffect(.degrees(reduceMotion ? 0 : vm.leftLimbAngle))
                HStack(spacing: 3) {
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                }
                .rotationEffect(.degrees(reduceMotion ? 0 : vm.rightLimbAngle))
            }
            .offset(y: size * 0.38)

            // Frog Main Body
            RoundedRectangle(cornerRadius: size * 0.38, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.42, green: 0.88, blue: 0.42),
                            Color(red: 0.20, green: 0.68, blue: 0.26)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.38, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color(red: 0.15, green: 0.50, blue: 0.20).opacity(0.30), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 1.02, height: size * 0.80)
                .offset(y: size * 0.06)

            // Pale Mint Belly / Vocal Sac Patch (inflates during breath emote)
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Color(red: 0.88, green: 0.98, blue: 0.86))
                .frame(width: size * 0.60, height: size * 0.36)
                .scaleEffect(reduceMotion ? 1.0 : vm.bellyPulseScale)
                .offset(y: size * 0.24)

            // Articulated Frog Head Cluster
            ZStack {
                HStack(spacing: size * 0.22) {
                    pipEye(isLeft: true)
                    pipEye(isLeft: false)
                }
                .offset(y: -size * 0.24 + (reduceMotion ? 0 : vm.eyeSquishY * size))

                // Rosy Blushing Cheeks
                HStack {
                    Circle()
                        .fill(Color(red: 1.0, green: 0.45, blue: 0.55).opacity(0.55))
                        .frame(width: size * 0.18, height: size * 0.10)
                    Spacer()
                    Circle()
                        .fill(Color(red: 1.0, green: 0.45, blue: 0.55).opacity(0.55))
                        .frame(width: size * 0.18, height: size * 0.10)
                }
                .padding(.horizontal, size * 0.12)
                .offset(y: size * 0.08)

                // Wide Froggy Smile
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.32, y: 0),
                        control: CGPoint(x: size * 0.16, y: currentMood == .celebrating ? size * 0.16 : size * 0.10)
                    )
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.038), lineCap: .round))
                .frame(width: size * 0.32, height: size * 0.08)
                .offset(y: size * 0.12)
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : vm.headTiltAngle))
            .offset(x: reduceMotion ? 0 : vm.headYawOffset * size)

            if !hasEmote && currentMood == .encouraging {
                Image(systemName: "drop.fill")
                    .font(.system(size: size * 0.16))
                    .foregroundColor(PlayfulColor.skyBlue)
                    .offset(y: -size * 0.42)
            }
        }
        .frame(width: size * 1.06, height: size * 0.98)
    }

    private func pipEye(isLeft: Bool) -> some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.48, green: 0.90, blue: 0.48), Color(red: 0.24, green: 0.72, blue: 0.30)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.40, height: size * 0.40)
                .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: max(1.5, size * 0.03)))

            Circle()
                .fill(Color(red: 1.0, green: 0.82, blue: 0.28))
                .frame(width: size * 0.32, height: size * 0.32)

            if isEyeClosed(isLeft: isLeft) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.22, y: 0), control: CGPoint(x: size * 0.11, y: size * 0.08))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.22, height: size * 0.06)
            } else if shouldShowStarEyes {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.18))
                    .foregroundColor(PlayfulColor.sunflower)
            } else {
                ZStack {
                    Capsule()
                        .fill(PlayfulColor.slateText)
                        .frame(width: size * 0.20, height: size * 0.14)

                    Circle()
                        .fill(Color.white)
                        .frame(width: size * 0.07, height: size * 0.07)
                        .offset(x: size * 0.04, y: -size * 0.03)
                }
                .offset(vm.pupilOffset)
            }
        }
    }

    // =========================================================================
    // MARK: - 3. OLLIE: The 20/20 Owl
    // =========================================================================
    private var ollieCharacterBody: some View {
        ZStack {
            // Owl Torso & Independent Flappable Wings
            ZStack {
                // Main Rounded Body
                RoundedRectangle(cornerRadius: size * 0.44, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.96, green: 0.72, blue: 0.34),
                                Color(red: 0.84, green: 0.52, blue: 0.22)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.44, style: .continuous)
                            .stroke(Color.white.opacity(0.8), lineWidth: max(1.5, size * 0.03))
                    )

                // Belly Patch with Feathery Chevrons
                RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                    .fill(Color(red: 0.98, green: 0.94, blue: 0.86))
                    .frame(width: size * 0.56, height: size * 0.42)
                    .scaleEffect(reduceMotion ? 1.0 : vm.bellyPulseScale)
                    .offset(y: size * 0.24)

                // Independent Shoulder-Pivoted Wings (positive angle = left wing up; negative = right wing up)
                HStack {
                    Capsule()
                        .fill(Color(red: 0.76, green: 0.44, blue: 0.16))
                        .frame(width: size * 0.18, height: size * 0.44)
                        .rotationEffect(
                            .degrees(reduceMotion ? -10 : (vm.leftLimbAngle + vm.wingAngle - 10)),
                            anchor: UnitPoint(x: 0.75, y: 0.18)
                        )
                        .offset(y: reduceMotion ? 0 : vm.leftLimbOffsetY * size)
                    Spacer()
                    Capsule()
                        .fill(Color(red: 0.76, green: 0.44, blue: 0.16))
                        .frame(width: size * 0.18, height: size * 0.44)
                        .rotationEffect(
                            .degrees(reduceMotion ? 10 : (vm.rightLimbAngle - vm.wingAngle + 10)),
                            anchor: UnitPoint(x: 0.25, y: 0.18)
                        )
                        .offset(y: reduceMotion ? 0 : vm.rightLimbOffsetY * size)
                }
                .padding(.horizontal, -size * 0.06)
                .offset(y: size * 0.12)
            }
            .frame(width: size * 0.96, height: size * 0.94)

            // Articulated Owl Head Cluster (ear horns, spectacles, eyes, beak move together on neck turn)
            ZStack {
                HStack {
                    TriangleEarShape()
                        .fill(Color(red: 0.78, green: 0.46, blue: 0.18))
                        .frame(width: size * 0.22, height: size * 0.22)
                        .rotationEffect(.degrees(-15))
                    Spacer()
                    TriangleEarShape()
                        .fill(Color(red: 0.78, green: 0.46, blue: 0.18))
                        .frame(width: size * 0.22, height: size * 0.22)
                        .rotationEffect(.degrees(15))
                }
                .padding(.horizontal, size * 0.04)
                .offset(y: -size * 0.36)

                HStack(spacing: size * 0.04) {
                    ollieEye(isLeft: true)
                    ollieEye(isLeft: false)
                }
                .offset(y: -size * 0.06)

                Path { path in
                    path.move(to: CGPoint(x: size * 0.07, y: 0))
                    path.addLine(to: CGPoint(x: size * 0.14, y: size * 0.10))
                    path.addLine(to: CGPoint(x: 0, y: size * 0.10))
                    path.closeSubpath()
                }
                .fill(PlayfulColor.sunflower)
                .frame(width: size * 0.14, height: size * 0.10)
                .rotationEffect(.degrees(180))
                .offset(y: size * 0.08)
            }
            .frame(width: size * 0.96, height: size * 0.94)
            .rotationEffect(.degrees(reduceMotion ? 0 : vm.headTiltAngle))
            .offset(x: reduceMotion ? 0 : vm.headYawOffset * size)
        }
    }

    private func ollieEye(isLeft: Bool) -> some View {
        ZStack {
            Circle()
                .fill(PlayfulColor.sunflower.opacity(0.35))
                .frame(width: size * 0.38, height: size * 0.38)
            Circle()
                .stroke(PlayfulColor.sunflower, lineWidth: max(2.5, size * 0.04))
                .frame(width: size * 0.38, height: size * 0.38)

            Circle()
                .fill(Color.white)
                .frame(width: size * 0.32, height: size * 0.32)

            if isEyeClosed(isLeft: isLeft) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.22, y: 0), control: CGPoint(x: size * 0.11, y: size * 0.08))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.22, height: size * 0.06)
            } else if shouldShowStarEyes {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.18))
                    .foregroundColor(PlayfulColor.sunflower)
            } else {
                Circle()
                    .fill(PlayfulColor.slateText)
                    .frame(width: size * 0.20, height: size * 0.20)
                    .overlay(
                        Circle()
                            .fill(Color.white)
                            .frame(width: size * 0.08, height: size * 0.08)
                            .offset(x: size * 0.04, y: -size * 0.04)
                    )
                    .offset(vm.pupilOffset)
            }
        }
    }

    // =========================================================================
    // MARK: - 3. KOA: The Zen Koala (Slow Pauses & Posture Relaxation)
    // =========================================================================
    private var koaCharacterBody: some View {
        ZStack {
            // Big Fluffy Koala Ears (independent articulation)
            HStack {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.60, green: 0.64, blue: 0.70))
                        .frame(width: size * 0.38, height: size * 0.38)
                    Circle()
                        .fill(Color(red: 0.94, green: 0.82, blue: 0.86))
                        .frame(width: size * 0.24, height: size * 0.24)
                }
                .rotationEffect(.degrees(reduceMotion ? -8 : (vm.leftLimbAngle + vm.wingAngle - 8)), anchor: .bottomTrailing)
                .offset(y: reduceMotion ? 0 : vm.leftLimbOffsetY * size)

                Spacer()

                ZStack {
                    Circle()
                        .fill(Color(red: 0.60, green: 0.64, blue: 0.70))
                        .frame(width: size * 0.38, height: size * 0.38)
                    Circle()
                        .fill(Color(red: 0.94, green: 0.82, blue: 0.86))
                        .frame(width: size * 0.24, height: size * 0.24)
                }
                .rotationEffect(.degrees(reduceMotion ? 8 : (vm.rightLimbAngle - vm.wingAngle + 8)), anchor: .bottomLeading)
                .offset(y: reduceMotion ? 0 : vm.rightLimbOffsetY * size)
            }
            .padding(.horizontal, -size * 0.04)
            .offset(y: -size * 0.26)

            // Main Koala Body & Head
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.66, green: 0.70, blue: 0.76),
                            Color(red: 0.52, green: 0.56, blue: 0.62)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.12), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 0.98, height: size * 0.90)

            // Soft White Chest Patch
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Color(red: 0.96, green: 0.96, blue: 0.98))
                .frame(width: size * 0.52, height: size * 0.32)
                .scaleEffect(reduceMotion ? 1.0 : vm.bellyPulseScale)
                .offset(y: size * 0.26)

            // Articulated Koala Facial Cluster
            ZStack {
                HStack(spacing: size * 0.26) {
                    koaEye(isLeft: true)
                    koaEye(isLeft: false)
                }
                .offset(y: -size * 0.08)

                Capsule()
                    .fill(Color(red: 0.16, green: 0.18, blue: 0.22))
                    .frame(width: size * 0.28, height: size * 0.36)
                    .overlay(
                        Ellipse()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: size * 0.10, height: size * 0.06)
                            .offset(x: -size * 0.04, y: -size * 0.08)
                    )
                    .offset(y: size * 0.04)

                HStack {
                    Spacer()
                    ZStack {
                        Capsule()
                            .fill(Color(red: 0.28, green: 0.78, blue: 0.44))
                            .frame(width: size * 0.24, height: size * 0.10)
                            .rotationEffect(.degrees(-25))
                            .overlay(
                                Path { path in
                                    path.move(to: CGPoint(x: 2, y: size * 0.05))
                                    path.addLine(to: CGPoint(x: size * 0.22, y: size * 0.05))
                                }
                                .stroke(Color.white.opacity(0.4), lineWidth: 1)
                            )
                    }
                }
                .padding(.trailing, size * 0.08)
                .offset(y: size * 0.16)

                HStack {
                    Circle().fill(Color(red: 1.0, green: 0.60, blue: 0.70).opacity(0.45)).frame(width: size * 0.14, height: size * 0.08)
                    Spacer()
                    Circle().fill(Color(red: 1.0, green: 0.60, blue: 0.70).opacity(0.45)).frame(width: size * 0.14, height: size * 0.08)
                }
                .padding(.horizontal, size * 0.10)
                .offset(y: size * 0.06)
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : vm.headTiltAngle))
            .offset(x: reduceMotion ? 0 : vm.headYawOffset * size)
        }
        .frame(width: size * 1.08, height: size * 0.98)
    }

    private func koaEye(isLeft: Bool) -> some View {
        ZStack {
            if isEyeClosed(isLeft: isLeft) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.04)
            } else if shouldShowStarEyes {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.16))
                    .foregroundColor(PlayfulColor.sunflower)
            } else {
                Circle()
                    .fill(PlayfulColor.slateText)
                    .frame(width: size * 0.16, height: size * 0.16)
                    .overlay(
                        Circle()
                            .fill(Color.white)
                            .frame(width: size * 0.06, height: size * 0.06)
                            .offset(x: size * 0.03, y: -size * 0.03)
                    )
                    .offset(vm.pupilOffset)
            }
        }
    }

    // =========================================================================
    // MARK: - 4. BARNABY: The Curious Bunny (Looking 20 Feet Away)
    // =========================================================================
    private var barnabyCharacterBody: some View {
        ZStack {
            // Tall Bunny Ears with Independent Base-Pivoted Articulation
            HStack(spacing: size * 0.12) {
                ZStack {
                    Capsule()
                        .fill(Color(red: 0.96, green: 0.92, blue: 0.88))
                        .frame(width: size * 0.18, height: size * 0.48)
                        .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                    Capsule()
                        .fill(Color(red: 0.98, green: 0.72, blue: 0.78))
                        .frame(width: size * 0.10, height: size * 0.36)
                }
                .rotationEffect(.degrees(reduceMotion ? -10 : (-10 + vm.leftLimbAngle + vm.wingAngle * 0.3)), anchor: .bottom)
                .offset(y: reduceMotion ? 0 : vm.leftLimbOffsetY * size)

                ZStack {
                    Capsule()
                        .fill(Color(red: 0.96, green: 0.92, blue: 0.88))
                        .frame(width: size * 0.18, height: size * 0.48)
                        .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                    Capsule()
                        .fill(Color(red: 0.98, green: 0.72, blue: 0.78))
                        .frame(width: size * 0.10, height: size * 0.36)
                }
                .rotationEffect(.degrees(reduceMotion ? 12 : (12 + vm.rightLimbAngle - vm.wingAngle * 0.3)), anchor: .bottom)
                .offset(y: reduceMotion ? 0 : vm.rightLimbOffsetY * size)
            }
            .offset(y: -size * 0.44)

            // Rounded Bunny Body / Head
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.99, green: 0.96, blue: 0.93),
                            Color(red: 0.92, green: 0.86, blue: 0.80)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                        .stroke(Color.white.opacity(0.9), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.10), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 0.96, height: size * 0.86)
                .offset(y: size * 0.06)

            // Articulated Bunny Facial Cluster
            ZStack {
                HStack {
                    Circle().fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55)).frame(width: size * 0.16, height: size * 0.10)
                    Spacer()
                    Circle().fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55)).frame(width: size * 0.16, height: size * 0.10)
                }
                .padding(.horizontal, size * 0.12)
                .offset(y: size * 0.12)

                HStack(spacing: size * 0.22) {
                    barnabyEye(isLeft: true)
                    barnabyEye(isLeft: false)
                }
                .offset(y: -size * 0.02)

                Path { path in
                    path.move(to: CGPoint(x: size * 0.06, y: size * 0.08))
                    path.addLine(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: size * 0.12, y: 0))
                    path.closeSubpath()
                }
                .fill(Color(red: 0.98, green: 0.50, blue: 0.62))
                .frame(width: size * 0.12, height: size * 0.08)
                .offset(y: size * 0.12)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.08, y: 0), control: CGPoint(x: size * 0.04, y: size * 0.06))
                    path.addQuadCurve(to: CGPoint(x: size * 0.16, y: 0), control: CGPoint(x: size * 0.12, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(1.8, size * 0.03), lineCap: .round))
                .frame(width: size * 0.16, height: size * 0.06)
                .offset(y: size * 0.20)

                HStack {
                    VStack(spacing: 3) {
                        Capsule().fill(PlayfulColor.slateText.opacity(0.4)).frame(width: size * 0.12, height: 1.2).rotationEffect(.degrees(-8))
                        Capsule().fill(PlayfulColor.slateText.opacity(0.4)).frame(width: size * 0.12, height: 1.2).rotationEffect(.degrees(8))
                    }
                    Spacer()
                    VStack(spacing: 3) {
                        Capsule().fill(PlayfulColor.slateText.opacity(0.4)).frame(width: size * 0.12, height: 1.2).rotationEffect(.degrees(8))
                        Capsule().fill(PlayfulColor.slateText.opacity(0.4)).frame(width: size * 0.12, height: 1.2).rotationEffect(.degrees(-8))
                    }
                }
                .padding(.horizontal, size * 0.06)
                .offset(y: size * 0.14)
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : vm.headTiltAngle))
            .offset(x: reduceMotion ? 0 : vm.headYawOffset * size)
        }
        .frame(width: size * 0.98, height: size * 1.08)
    }

    private func barnabyEye(isLeft: Bool) -> some View {
        ZStack {
            if isEyeClosed(isLeft: isLeft) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.15, y: 0), control: CGPoint(x: size * 0.075, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.15, height: size * 0.04)
            } else if shouldShowStarEyes {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.18))
                    .foregroundColor(PlayfulColor.coral)
            } else {
                Circle()
                    .fill(Color(red: 0.22, green: 0.16, blue: 0.24))
                    .frame(width: size * 0.18, height: size * 0.18)
                    .overlay(
                        ZStack {
                            Circle().fill(Color.white).frame(width: size * 0.08, height: size * 0.08).offset(x: size * 0.04, y: -size * 0.04)
                            Circle().fill(Color.white.opacity(0.75)).frame(width: size * 0.04, height: size * 0.04).offset(x: -size * 0.03, y: size * 0.03)
                        }
                    )
                    .offset(vm.pupilOffset)
            }
        }
    }

    // =========================================================================
    // MARK: - 5. FINLEY: The Sea Otter (Face & Eye Relaxation, Refreshing Waters)
    // =========================================================================
    private var finleyCharacterBody: some View {
        ZStack {
            // Cute Rounded Otter Ears
            HStack {
                Circle()
                    .fill(Color(red: 0.46, green: 0.30, blue: 0.18))
                    .frame(width: size * 0.20, height: size * 0.20)
                Spacer()
                Circle()
                    .fill(Color(red: 0.46, green: 0.30, blue: 0.18))
                    .frame(width: size * 0.20, height: size * 0.20)
            }
            .padding(.horizontal, size * 0.04)
            .offset(y: -size * 0.32)

            // Warm Caramel Otter Body
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.60, green: 0.40, blue: 0.26),
                            Color(red: 0.46, green: 0.28, blue: 0.16)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.12), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 0.98, height: size * 0.92)

            // Articulated Otter Face & Whiskers Cluster
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(Color(red: 0.96, green: 0.90, blue: 0.82))
                    .frame(width: size * 0.62, height: size * 0.42)
                    .offset(y: size * 0.14)

                HStack(spacing: size * 0.26) {
                    finleyEye(isLeft: true)
                    finleyEye(isLeft: false)
                }
                .offset(y: -size * 0.08)

                Path { path in
                    path.move(to: CGPoint(x: size * 0.07, y: size * 0.07))
                    path.addLine(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: size * 0.14, y: 0))
                    path.closeSubpath()
                }
                .fill(Color(red: 0.14, green: 0.12, blue: 0.16))
                .frame(width: size * 0.14, height: size * 0.07)
                .offset(y: size * 0.06)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.09, y: 0), control: CGPoint(x: size * 0.045, y: size * 0.06))
                    path.addQuadCurve(to: CGPoint(x: size * 0.18, y: 0), control: CGPoint(x: size * 0.135, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(1.8, size * 0.03), lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.06)
                .offset(y: size * 0.16)
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : vm.headTiltAngle))
            .offset(x: reduceMotion ? 0 : vm.headYawOffset * size)

            // Playful Articulated Paws (raise overhead in stretch or rub face/cheeks in blink!)
            ZStack {
                Capsule()
                    .fill(Color(red: 0.70, green: 0.76, blue: 0.82))
                    .frame(width: size * 0.24, height: size * 0.14)
                    .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1))

                HStack(spacing: size * 0.08) {
                    Circle()
                        .fill(Color(red: 0.50, green: 0.32, blue: 0.20))
                        .frame(width: size * 0.18, height: size * 0.18)
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                        .rotationEffect(.degrees(reduceMotion ? 0 : vm.leftLimbAngle + (shouldShowStarEyes ? -20 : 0)))
                        .offset(y: reduceMotion ? 0 : vm.leftLimbOffsetY * size)

                    Circle()
                        .fill(Color(red: 0.50, green: 0.32, blue: 0.20))
                        .frame(width: size * 0.18, height: size * 0.18)
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                        .rotationEffect(.degrees(reduceMotion ? 0 : vm.rightLimbAngle + (shouldShowStarEyes ? 20 : 0)))
                        .offset(y: reduceMotion ? 0 : vm.rightLimbOffsetY * size)
                }
            }
            .offset(y: size * 0.30)
        }
        .frame(width: size * 1.02, height: size * 0.96)
    }

    private func finleyEye(isLeft: Bool) -> some View {
        ZStack {
            if isEyeClosed(isLeft: isLeft) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: size * 0.05))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.04)
            } else if shouldShowStarEyes {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.16))
                    .foregroundColor(PlayfulColor.skyBlue)
            } else {
                Circle()
                    .fill(Color(red: 0.18, green: 0.14, blue: 0.16))
                    .frame(width: size * 0.16, height: size * 0.16)
                    .overlay(
                        Circle()
                            .fill(Color.white)
                            .frame(width: size * 0.06, height: size * 0.06)
                            .offset(x: size * 0.03, y: -size * 0.03)
                    )
                    .offset(vm.pupilOffset)
            }
        }
    }

    // =========================================================================
    // MARK: - Accessories: Celebrations & Sleep
    // =========================================================================
    private var celebrationDecorations: some View {
        ZStack {
            Image(systemName: "star.fill")
                .font(.system(size: size * 0.18))
                .foregroundColor(PlayfulColor.sunflower)
                .offset(x: -size * 0.42, y: -size * 0.42)
                .rotationEffect(.degrees(-15))

            Image(systemName: "sparkle")
                .font(.system(size: size * 0.22))
                .foregroundColor(PlayfulColor.mintGreen)
                .offset(x: size * 0.44, y: -size * 0.38)

            Image(systemName: "star.fill")
                .font(.system(size: size * 0.14))
                .foregroundColor(PlayfulColor.coral)
                .offset(x: size * 0.40, y: size * 0.30)
        }
    }

    private var sleepyDecorations: some View {
        HStack(spacing: 4) {
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("z")
                    .font(.system(size: size * 0.12, weight: .bold, design: .rounded))
                    .foregroundColor(PlayfulColor.grape.opacity(0.8))
                Text("Z")
                    .font(.system(size: size * 0.18, weight: .heavy, design: .rounded))
                    .foregroundColor(PlayfulColor.grape)
                    .offset(x: 4, y: -2)
            }
            .offset(x: -size * 0.05, y: -size * 0.35)
        }
    }
}

// =============================================================================
// MARK: - Reusable Vector Shapes for Characters
// =============================================================================
struct TriangleEarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
