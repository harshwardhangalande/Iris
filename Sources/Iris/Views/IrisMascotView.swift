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
    @Published public var bounceOffset: CGFloat = 0.0
    @Published public var pupilOffset: CGSize = .zero
    @Published public var wingAngle: Double = 0.0
    @Published public var sproutScale: CGFloat = 1.0
    @Published public var sproutBloom: Bool = false

    private var blinkTimer: Timer?
    private var lookTimer: Timer?

    deinit {
        stopAnimations()
    }

    public func startAnimations(size: CGFloat, getMood: @escaping () -> MascotMood, reduceMotion: Bool) {
        guard !reduceMotion else { return }

        stopAnimations()
        scheduleNextBlink(getMood: getMood)

        lookTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let currentMood = getMood()
            if currentMood == .encouraging {
                let randomX = CGFloat.random(in: -size * 0.08...size * 0.08)
                let randomY = CGFloat.random(in: -size * 0.04...size * 0.04)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                    self.pupilOffset = CGSize(width: randomX, height: randomY)
                }
            } else if currentMood == .celebrating {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.48)) {
                    self.bounceOffset = -12
                    self.wingAngle = -25.0
                    self.sproutBloom = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.65)) {
                        self.bounceOffset = 0
                        self.wingAngle = 0.0
                    }
                }
            } else {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    self.pupilOffset = .zero
                    self.bounceOffset = 0
                    self.wingAngle = 0.0
                    self.sproutBloom = false
                }
            }
        }
    }

    private func scheduleNextBlink(getMood: @escaping () -> MascotMood) {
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeInOut(duration: 0.08)) {
                    self.isBlinking = false
                }
                self.scheduleNextBlink(getMood: getMood)
            }
        }
    }

    public func stopAnimations() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        lookTimer?.invalidate()
        lookTimer = nil
    }
}

public struct IrisMascotView: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = MascotViewModel()

    let size: CGFloat
    var forcedMood: MascotMood?
    var forcedCharacter: MascotCharacter?

    public init(size: CGFloat = 88, mood: MascotMood? = nil, character: MascotCharacter? = nil) {
        self.size = size
        self.forcedMood = mood
        self.forcedCharacter = character
    }

    private var activeCharacter: MascotCharacter {
        forcedCharacter ?? settings.activeMascot
    }

    private var currentMood: MascotMood {
        if let forced = forcedMood { return forced }
        switch timerManager.state {
        case .inBreak:
            return .encouraging
        case .working, .idle, .paused:
            return .idle
        }
    }

    private var isDark: Bool {
        colorScheme == .dark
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
            .offset(y: reduceMotion ? 0.0 : vm.bounceOffset)

            // State Overlays (Stars / Zzz)
            if currentMood == .celebrating {
                celebrationDecorations
            } else if currentMood == .sleepy {
                sleepyDecorations
            }
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .onAppear {
            vm.startAnimations(size: size, getMood: { self.currentMood }, reduceMotion: reduceMotion)
        }
        .onDisappear {
            vm.stopAnimations()
        }
        .onChange(of: currentMood) { newMood in
            if newMood == .celebrating {
                vm.startAnimations(size: size, getMood: { self.currentMood }, reduceMotion: reduceMotion)
            }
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
                HStack(spacing: 3) {
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                    Circle().fill(Color(red: 0.98, green: 0.78, blue: 0.22)).frame(width: size * 0.10, height: size * 0.10)
                }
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

            // Pale Mint Belly Patch
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Color(red: 0.88, green: 0.98, blue: 0.86))
                .frame(width: size * 0.60, height: size * 0.36)
                .offset(y: size * 0.24)

            // Raised Frog Eye Spheres (perched on top of head)
            HStack(spacing: size * 0.22) {
                pipEye
                pipEye
            }
            .offset(y: -size * 0.24)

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

            // Break / Celebration Accessory
            if currentMood == .encouraging {
                // Cooling dewdrop on head
                Image(systemName: "drop.fill")
                    .font(.system(size: size * 0.16))
                    .foregroundColor(PlayfulColor.skyBlue)
                    .offset(y: -size * 0.42)
            }
        }
        .frame(width: size * 1.06, height: size * 0.98)
    }

    private var pipEye: some View {
        ZStack {
            // Raised Frog Eye Socket (Green Backing)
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

            // Golden Iris Background
            Circle()
                .fill(Color(red: 1.0, green: 0.82, blue: 0.28))
                .frame(width: size * 0.32, height: size * 0.32)

            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.22, y: 0), control: CGPoint(x: size * 0.11, y: size * 0.08))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.22, height: size * 0.06)
            } else if currentMood == .celebrating {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.18))
                    .foregroundColor(PlayfulColor.sunflower)
            } else {
                // Horizontal Oval Frog Pupil with Shimmer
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
            // Owl Body with Ear Horns
            ZStack {
                // Ear Horns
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
                    .offset(y: size * 0.24)

                // Flappable Wings
                HStack {
                    Capsule()
                        .fill(Color(red: 0.76, green: 0.44, blue: 0.16))
                        .frame(width: size * 0.18, height: size * 0.44)
                        .rotationEffect(.degrees(vm.wingAngle - 10))
                    Spacer()
                    Capsule()
                        .fill(Color(red: 0.76, green: 0.44, blue: 0.16))
                        .frame(width: size * 0.18, height: size * 0.44)
                        .rotationEffect(.degrees(-vm.wingAngle + 10))
                }
                .padding(.horizontal, -size * 0.06)
                .offset(y: size * 0.12)
            }
            .frame(width: size * 0.96, height: size * 0.94)

            // Giant Owl Eyes (Spectacle Rims)
            HStack(spacing: size * 0.04) {
                ollieEye
                ollieEye
            }
            .offset(y: -size * 0.06)

            // Cute Triangular Beak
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
    }

    private var ollieEye: some View {
        ZStack {
            // Amber Eye Frame
            Circle()
                .fill(PlayfulColor.sunflower.opacity(0.35))
                .frame(width: size * 0.38, height: size * 0.38)
            Circle()
                .stroke(PlayfulColor.sunflower, lineWidth: max(2.5, size * 0.04))
                .frame(width: size * 0.38, height: size * 0.38)

            // Eye White
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.32, height: size * 0.32)

            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.22, y: 0), control: CGPoint(x: size * 0.11, y: size * 0.08))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.22, height: size * 0.06)
            } else if currentMood == .celebrating {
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
            // Big Fluffy Koala Ears
            HStack {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.60, green: 0.64, blue: 0.70))
                        .frame(width: size * 0.38, height: size * 0.38)
                    Circle()
                        .fill(Color(red: 0.94, green: 0.82, blue: 0.86))
                        .frame(width: size * 0.24, height: size * 0.24)
                }
                .rotationEffect(.degrees(vm.wingAngle - 8))

                Spacer()

                ZStack {
                    Circle()
                        .fill(Color(red: 0.60, green: 0.64, blue: 0.70))
                        .frame(width: size * 0.38, height: size * 0.38)
                    Circle()
                        .fill(Color(red: 0.94, green: 0.82, blue: 0.86))
                        .frame(width: size * 0.24, height: size * 0.24)
                }
                .rotationEffect(.degrees(-vm.wingAngle + 8))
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
                .offset(y: size * 0.26)

            // Koala Eyes
            HStack(spacing: size * 0.26) {
                koaEye
                koaEye
            }
            .offset(y: -size * 0.08)

            // Prominent Koala Oval Black Nose
            Capsule()
                .fill(Color(red: 0.16, green: 0.18, blue: 0.22))
                .frame(width: size * 0.28, height: size * 0.36)
                .overlay(
                    // Soft highlight shine on nose
                    Ellipse()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: size * 0.10, height: size * 0.06)
                        .offset(x: -size * 0.04, y: -size * 0.08)
                )
                .offset(y: size * 0.04)

            // Eucalyptus Leaf in Mouth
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

            // Gentle Pink Blush Cheeks
            HStack {
                Circle().fill(Color(red: 1.0, green: 0.60, blue: 0.70).opacity(0.45)).frame(width: size * 0.14, height: size * 0.08)
                Spacer()
                Circle().fill(Color(red: 1.0, green: 0.60, blue: 0.70).opacity(0.45)).frame(width: size * 0.14, height: size * 0.08)
            }
            .padding(.horizontal, size * 0.10)
            .offset(y: size * 0.06)
        }
        .frame(width: size * 1.08, height: size * 0.98)
    }

    private var koaEye: some View {
        ZStack {
            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.04)
            } else if currentMood == .celebrating {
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
            // Tall Bunny Ears with Inner Rose Shading
            HStack(spacing: size * 0.12) {
                // Left Ear (slightly tilted)
                ZStack {
                    Capsule()
                        .fill(Color(red: 0.96, green: 0.92, blue: 0.88))
                        .frame(width: size * 0.18, height: size * 0.48)
                        .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                    Capsule()
                        .fill(Color(red: 0.98, green: 0.72, blue: 0.78))
                        .frame(width: size * 0.10, height: size * 0.36)
                }
                .rotationEffect(.degrees(-10 + vm.wingAngle * 0.3))

                // Right Ear (tilted opposite)
                ZStack {
                    Capsule()
                        .fill(Color(red: 0.96, green: 0.92, blue: 0.88))
                        .frame(width: size * 0.18, height: size * 0.48)
                        .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                    Capsule()
                        .fill(Color(red: 0.98, green: 0.72, blue: 0.78))
                        .frame(width: size * 0.10, height: size * 0.36)
                }
                .rotationEffect(.degrees(12 - vm.wingAngle * 0.3))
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

            // Pink Cheeks
            HStack {
                Circle().fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55)).frame(width: size * 0.16, height: size * 0.10)
                Spacer()
                Circle().fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55)).frame(width: size * 0.16, height: size * 0.10)
            }
            .padding(.horizontal, size * 0.12)
            .offset(y: size * 0.12)

            // Big Bunny Eyes looking upward into the distance (20 ft away!)
            HStack(spacing: size * 0.22) {
                barnabyEye
                barnabyEye
            }
            .offset(y: -size * 0.02)

            // Tiny Pink Heart Nose
            Path { path in
                path.move(to: CGPoint(x: size * 0.06, y: size * 0.08))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: size * 0.12, y: 0))
                path.closeSubpath()
            }
            .fill(Color(red: 0.98, green: 0.50, blue: 0.62))
            .frame(width: size * 0.12, height: size * 0.08)
            .offset(y: size * 0.12)

            // Cheerful Bunny Mouth (w curve)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addQuadCurve(to: CGPoint(x: size * 0.08, y: 0), control: CGPoint(x: size * 0.04, y: size * 0.06))
                path.addQuadCurve(to: CGPoint(x: size * 0.16, y: 0), control: CGPoint(x: size * 0.12, y: size * 0.06))
            }
            .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(1.8, size * 0.03), lineCap: .round))
            .frame(width: size * 0.16, height: size * 0.06)
            .offset(y: size * 0.20)

            // Whiskers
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
        .frame(width: size * 0.98, height: size * 1.08)
    }

    private var barnabyEye: some View {
        ZStack {
            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.15, y: 0), control: CGPoint(x: size * 0.075, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.15, height: size * 0.04)
            } else if currentMood == .celebrating {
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

            // Cream Muzzle Patch
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(Color(red: 0.96, green: 0.90, blue: 0.82))
                .frame(width: size * 0.62, height: size * 0.42)
                .offset(y: size * 0.14)

            // Otter Eyes
            HStack(spacing: size * 0.26) {
                finleyEye
                finleyEye
            }
            .offset(y: -size * 0.08)

            // Heart / Triangle Black Nose
            Path { path in
                path.move(to: CGPoint(x: size * 0.07, y: size * 0.07))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: size * 0.14, y: 0))
                path.closeSubpath()
            }
            .fill(Color(red: 0.14, green: 0.12, blue: 0.16))
            .frame(width: size * 0.14, height: size * 0.07)
            .offset(y: size * 0.06)

            // Smiling Mouth & Whiskers
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addQuadCurve(to: CGPoint(x: size * 0.09, y: 0), control: CGPoint(x: size * 0.045, y: size * 0.06))
                path.addQuadCurve(to: CGPoint(x: size * 0.18, y: 0), control: CGPoint(x: size * 0.135, y: size * 0.06))
            }
            .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(1.8, size * 0.03), lineCap: .round))
            .frame(width: size * 0.18, height: size * 0.06)
            .offset(y: size * 0.16)

            // Playful Paws folded on chest holding a smooth pebble or clapping
            ZStack {
                // Smooth river stone held in paws
                Capsule()
                    .fill(Color(red: 0.70, green: 0.76, blue: 0.82))
                    .frame(width: size * 0.24, height: size * 0.14)
                    .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1))

                HStack(spacing: size * 0.08) {
                    Circle()
                        .fill(Color(red: 0.50, green: 0.32, blue: 0.20))
                        .frame(width: size * 0.18, height: size * 0.18)
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                        .rotationEffect(.degrees(currentMood == .celebrating ? -20 : 0))

                    Circle()
                        .fill(Color(red: 0.50, green: 0.32, blue: 0.20))
                        .frame(width: size * 0.18, height: size * 0.18)
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                        .rotationEffect(.degrees(currentMood == .celebrating ? 20 : 0))
                }
            }
            .offset(y: size * 0.30)
        }
        .frame(width: size * 1.02, height: size * 0.96)
    }

    private var finleyEye: some View {
        ZStack {
            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: size * 0.05))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.04)
            } else if currentMood == .celebrating {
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
struct TeardropVectorShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height

        p.move(to: CGPoint(x: w * 0.5, y: h * 0.05))
        p.addCurve(
            to: CGPoint(x: w * 0.96, y: h * 0.65),
            control1: CGPoint(x: w * 0.75, y: h * 0.25),
            control2: CGPoint(x: w * 0.98, y: h * 0.45)
        )
        p.addArc(
            center: CGPoint(x: w * 0.5, y: h * 0.65),
            radius: w * 0.46,
            startAngle: .degrees(0),
            endAngle: .degrees(180),
            clockwise: false
        )
        p.addCurve(
            to: CGPoint(x: w * 0.5, y: h * 0.05),
            control1: CGPoint(x: w * 0.02, y: h * 0.45),
            control2: CGPoint(x: w * 0.25, y: h * 0.25)
        )
        p.closeSubpath()
        return p
    }
}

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
