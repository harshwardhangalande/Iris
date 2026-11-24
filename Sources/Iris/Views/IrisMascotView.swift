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
    @Published public var breathScale: CGFloat = 1.0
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

        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            breathScale = 1.025
        }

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
                case .iris:
                    irisCharacterBody
                case .blinky:
                    blinkyCharacterBody
                case .ollie:
                    ollieCharacterBody
                case .mochi:
                    mochiCharacterBody
                case .pixel:
                    pixelCharacterBody
                }
            }
            .scaleEffect(reduceMotion ? 1.0 : vm.breathScale)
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
        case .iris:
            return PlayfulColor.skyBlue
        case .blinky:
            return PlayfulColor.mintGreen
        case .ollie:
            return PlayfulColor.sunflower
        case .mochi:
            return Color(red: 0.24, green: 0.88, blue: 0.75)
        case .pixel:
            return PlayfulColor.grape
        }
    }

    // =========================================================================
    // MARK: - 1. IRIS: The Cosmic Eye / Cyclops
    // =========================================================================
    private var irisCharacterBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.44, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.98, green: 0.99, blue: 1.0), Color(red: 0.88, green: 0.92, blue: 0.98)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.44, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.12), radius: size * 0.1, x: 0, y: size * 0.06)

            // Blushing Cheeks
            if currentMood != .sleepy {
                HStack {
                    Circle()
                        .fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55))
                        .frame(width: size * 0.22, height: size * 0.14)
                    Spacer()
                    Circle()
                        .fill(Color(red: 1.0, green: 0.55, blue: 0.65).opacity(0.55))
                        .frame(width: size * 0.22, height: size * 0.14)
                }
                .padding(.horizontal, size * 0.12)
                .offset(y: size * 0.12)
            }

            // Central Eye
            irisEyeCenterpiece

            // Mouth
            irisMouthExpression
                .offset(y: size * 0.28)
        }
        .frame(width: size, height: size * 0.96)
    }

    private var irisEyeCenterpiece: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.64, height: size * 0.64)
                .shadow(color: Color.black.opacity(0.08), radius: 3, x: 0, y: 2)

            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.44, y: 0),
                        control: CGPoint(x: size * 0.22, y: currentMood == .sleepy ? size * 0.08 : -size * 0.14)
                    )
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.05), lineCap: .round))
                .frame(width: size * 0.44, height: size * 0.1)
                .offset(y: -size * 0.02)
            } else if currentMood == .celebrating {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.46, y: 0),
                        control: CGPoint(x: size * 0.23, y: -size * 0.18)
                    )
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(3.0, size * 0.06), lineCap: .round))
                .frame(width: size * 0.46, height: size * 0.12)
                .offset(y: -size * 0.02)
            } else {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [PlayfulColor.skyBlue, Color(red: 0.12, green: 0.50, blue: 0.98)],
                                center: .center,
                                startRadius: 2,
                                endRadius: size * 0.25
                            )
                        )
                        .frame(width: size * 0.42, height: size * 0.42)

                    Circle()
                        .fill(PlayfulColor.slateText)
                        .frame(width: size * 0.24, height: size * 0.24)

                    Circle()
                        .fill(Color.white)
                        .frame(width: size * 0.11, height: size * 0.11)
                        .offset(x: size * 0.06, y: -size * 0.06)

                    Circle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: size * 0.05, height: size * 0.05)
                        .offset(x: -size * 0.05, y: size * 0.05)
                }
                .offset(vm.pupilOffset)
            }
        }
        .offset(y: -size * 0.04)
    }

    private var irisMouthExpression: some View {
        Group {
            switch currentMood {
            case .idle:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.18, y: 0), control: CGPoint(x: size * 0.09, y: size * 0.08))
                }
                .stroke(PlayfulColor.slateText.opacity(0.8), style: StrokeStyle(lineWidth: max(2.0, size * 0.035), lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.06)

            case .encouraging:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.24, y: 0), control: CGPoint(x: size * 0.12, y: size * 0.12))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.04), lineCap: .round))
                .frame(width: size * 0.24, height: size * 0.08)

            case .celebrating:
                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addQuadCurve(to: CGPoint(x: size * 0.26, y: 0), control: CGPoint(x: size * 0.13, y: size * 0.18))
                        path.closeSubpath()
                    }
                    .fill(PlayfulColor.coral)

                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addQuadCurve(to: CGPoint(x: size * 0.26, y: 0), control: CGPoint(x: size * 0.13, y: size * 0.18))
                    }
                    .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                }
                .frame(width: size * 0.26, height: size * 0.12)

            case .sleepy:
                Circle()
                    .stroke(PlayfulColor.slateText.opacity(0.7), lineWidth: max(1.8, size * 0.03))
                    .frame(width: size * 0.08, height: size * 0.08)
            }
        }
    }

    // =========================================================================
    // MARK: - 2. BLINKY: The Hydrating Tear Drop Sprite
    // =========================================================================
    private var blinkyCharacterBody: some View {
        ZStack {
            // Teardrop Shape Body
            TeardropVectorShape()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.32, green: 0.88, blue: 0.98),
                            Color(red: 0.10, green: 0.62, blue: 0.94)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    TeardropVectorShape()
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color(red: 0.10, green: 0.62, blue: 0.94).opacity(0.35), radius: size * 0.1, x: 0, y: size * 0.06)

            // Gloss Reflection Highlight
            Path { path in
                path.move(to: CGPoint(x: size * 0.44, y: size * 0.18))
                path.addQuadCurve(to: CGPoint(x: size * 0.24, y: size * 0.48), control: CGPoint(x: size * 0.28, y: size * 0.28))
            }
            .stroke(Color.white.opacity(0.65), style: StrokeStyle(lineWidth: max(2.0, size * 0.04), lineCap: .round))

            // Cheeks
            HStack {
                Circle()
                    .fill(Color(red: 1.0, green: 0.45, blue: 0.60).opacity(0.60))
                    .frame(width: size * 0.16, height: size * 0.10)
                Spacer()
                Circle()
                    .fill(Color(red: 1.0, green: 0.45, blue: 0.60).opacity(0.60))
                    .frame(width: size * 0.16, height: size * 0.10)
            }
            .padding(.horizontal, size * 0.18)
            .offset(y: size * 0.20)

            // Face (Eyes & Mouth)
            if currentMood == .encouraging {
                // Break Mode: Relaxing Cucumber Slices!
                HStack(spacing: size * 0.08) {
                    cucumberSliceView
                    cucumberSliceView
                }
                .offset(y: size * 0.10)
            } else {
                // Beaded Eyes
                HStack(spacing: size * 0.18) {
                    blinkyEye
                    blinkyEye
                }
                .offset(y: size * 0.10)
            }

            // Cheerful Mouth
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addQuadCurve(
                    to: CGPoint(x: size * 0.16, y: 0),
                    control: CGPoint(x: size * 0.08, y: currentMood == .sleepy ? size * 0.02 : size * 0.08)
                )
            }
            .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.0, size * 0.035), lineCap: .round))
            .frame(width: size * 0.16, height: size * 0.06)
            .offset(y: size * 0.26)
        }
        .frame(width: size * 0.94, height: size)
    }

    private var blinkyEye: some View {
        ZStack {
            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.04)
            } else if currentMood == .celebrating {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.14, y: 0), control: CGPoint(x: size * 0.07, y: -size * 0.08))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.06)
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
            }
        }
    }

    private var cucumberSliceView: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.40, green: 0.82, blue: 0.45))
                .frame(width: size * 0.22, height: size * 0.22)
            Circle()
                .stroke(Color(red: 0.15, green: 0.55, blue: 0.22), lineWidth: 2)
                .frame(width: size * 0.22, height: size * 0.22)
            Circle()
                .fill(Color(red: 0.65, green: 0.94, blue: 0.68))
                .frame(width: size * 0.14, height: size * 0.14)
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
    // MARK: - 4. MOCHI: The Zen Garden Pebble with Head Sprout
    // =========================================================================
    private var mochiCharacterBody: some View {
        ZStack {
            // Head Sprout or Blooming Flower
            ZStack {
                if vm.sproutBloom || currentMood == .celebrating {
                    // Blooming Flower
                    HStack(spacing: 2) {
                        Circle()
                            .fill(Color(red: 1.0, green: 0.45, blue: 0.70))
                            .frame(width: size * 0.18, height: size * 0.18)
                        Circle()
                            .fill(PlayfulColor.sunflower)
                            .frame(width: size * 0.14, height: size * 0.14)
                        Circle()
                            .fill(Color(red: 1.0, green: 0.45, blue: 0.70))
                            .frame(width: size * 0.18, height: size * 0.18)
                    }
                } else {
                    // Green Sprout
                    HStack(spacing: 2) {
                        Capsule()
                            .fill(PlayfulColor.mintGreen)
                            .frame(width: size * 0.08, height: size * 0.16)
                            .rotationEffect(.degrees(-35))
                        Capsule()
                            .fill(PlayfulColor.mintGreen)
                            .frame(width: size * 0.08, height: size * 0.16)
                            .rotationEffect(.degrees(35))
                    }
                }
            }
            .offset(y: -size * 0.42)

            // Zen Pebble Silhouette
            RoundedRectangle(cornerRadius: size * 0.38, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.88, green: 0.95, blue: 0.92),
                            Color(red: 0.72, green: 0.86, blue: 0.80)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.38, style: .continuous)
                        .stroke(Color.white.opacity(0.9), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.10), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 1.08, height: size * 0.80)

            // Blushing Cheeks
            HStack {
                Circle()
                    .fill(Color(red: 1.0, green: 0.60, blue: 0.65).opacity(0.55))
                    .frame(width: size * 0.18, height: size * 0.11)
                Spacer()
                Circle()
                    .fill(Color(red: 1.0, green: 0.60, blue: 0.65).opacity(0.55))
                    .frame(width: size * 0.18, height: size * 0.11)
            }
            .padding(.horizontal, size * 0.16)
            .offset(y: size * 0.08)

            // Minimalist Eyes
            HStack(spacing: size * 0.28) {
                mochiEye
                mochiEye
            }
            .offset(y: -size * 0.02)

            // Sweet Cat Smile (ω)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addQuadCurve(to: CGPoint(x: size * 0.08, y: 0), control: CGPoint(x: size * 0.04, y: size * 0.06))
                path.addQuadCurve(to: CGPoint(x: size * 0.16, y: 0), control: CGPoint(x: size * 0.12, y: size * 0.06))
            }
            .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.0, size * 0.035), lineCap: .round))
            .frame(width: size * 0.16, height: size * 0.05)
            .offset(y: size * 0.10)
        }
    }

    private var mochiEye: some View {
        ZStack {
            if vm.isBlinking || currentMood == .sleepy {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.12, y: 0), control: CGPoint(x: size * 0.06, y: size * 0.04))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                .frame(width: size * 0.12, height: size * 0.03)
            } else if currentMood == .celebrating {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: size * 0.12, y: 0), control: CGPoint(x: size * 0.06, y: -size * 0.06))
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: size * 0.12, height: size * 0.05)
            } else {
                Circle()
                    .fill(PlayfulColor.slateText)
                    .frame(width: size * 0.12, height: size * 0.12)
            }
        }
    }

    // =========================================================================
    // MARK: - 5. PIXEL: The Retro CRT Monitor Critter
    // =========================================================================
    private var pixelCharacterBody: some View {
        ZStack {
            // Antennas
            HStack(spacing: size * 0.40) {
                Capsule()
                    .fill(PlayfulColor.slateBase)
                    .frame(width: 3, height: size * 0.22)
                    .rotationEffect(.degrees(-20))
                    .overlay(Circle().fill(PlayfulColor.coral).frame(width: 8, height: 8).offset(y: -size * 0.11))
                Capsule()
                    .fill(PlayfulColor.slateBase)
                    .frame(width: 3, height: size * 0.22)
                    .rotationEffect(.degrees(20))
                    .overlay(Circle().fill(PlayfulColor.sunflower).frame(width: 8, height: 8).offset(y: -size * 0.11))
            }
            .offset(y: -size * 0.44)

            // Chunky CRT Outer Case
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.94, green: 0.94, blue: 0.96),
                            Color(red: 0.82, green: 0.83, blue: 0.88)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.03))
                )
                .shadow(color: Color.black.opacity(0.14), radius: size * 0.08, x: 0, y: size * 0.05)
                .frame(width: size * 1.04, height: size * 0.88)

            // Recessed Dark Screen Display
            RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                .fill(Color(red: 0.08, green: 0.10, blue: 0.14))
                .frame(width: size * 0.82, height: size * 0.64)
                .overlay(
                    // Subtle CRT scanlines
                    VStack(spacing: 3) {
                        ForEach(0..<10, id: \.self) { _ in
                            Divider().background(Color.white.opacity(0.04))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
                )
                .shadow(color: PlayfulColor.mintGreen.opacity(0.25), radius: 6, x: 0, y: 0)

            // Digital Face Expression (Glowing Phosphor)
            pixelDigitalFace
                .foregroundColor(PlayfulColor.mintGreen)

            // Power LED Indicator
            Circle()
                .fill(PlayfulColor.mintGreen)
                .frame(width: 5, height: 5)
                .offset(x: size * 0.38, y: size * 0.32)
        }
    }

    private var pixelDigitalFace: some View {
        Group {
            if currentMood == .encouraging {
                // Cool 8-bit Sunglasses [ ⌐■_■ ]
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(PlayfulColor.mintGreen)
                        .frame(width: size * 0.20, height: size * 0.14)
                    Rectangle()
                        .fill(PlayfulColor.mintGreen)
                        .frame(width: size * 0.08, height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(PlayfulColor.mintGreen)
                        .frame(width: size * 0.20, height: size * 0.14)
                }
            } else if currentMood == .celebrating {
                // Star Eyes [ ★ _ ★ ]
                HStack(spacing: size * 0.18) {
                    Image(systemName: "star.fill")
                        .font(.system(size: size * 0.16))
                    Image(systemName: "star.fill")
                        .font(.system(size: size * 0.16))
                }
            } else if currentMood == .sleepy || vm.isBlinking {
                // Sleepy Lines [ - _ - ]
                HStack(spacing: size * 0.18) {
                    Capsule().frame(width: size * 0.16, height: 3.5)
                    Capsule().frame(width: size * 0.16, height: 3.5)
                }
            } else {
                // Cheerful Digital Eyes [ ^ _ ^ ]
                HStack(spacing: size * 0.18) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: size * 0.14, weight: .black))
                    Image(systemName: "chevron.up")
                        .font(.system(size: size * 0.14, weight: .black))
                }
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
