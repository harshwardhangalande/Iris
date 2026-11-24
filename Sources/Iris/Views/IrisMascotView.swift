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
                    self.bounceOffset = -10
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.65)) {
                        self.bounceOffset = 0
                    }
                }
            } else {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    self.pupilOffset = .zero
                    self.bounceOffset = 0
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
    @ObservedObject var timerManager = TimerManager.shared
    @StateObject private var vm = MascotViewModel()

    let size: CGFloat
    var forcedMood: MascotMood?

    public init(size: CGFloat = 88, mood: MascotMood? = nil) {
        self.size = size
        self.forcedMood = mood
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

    public var body: some View {
        ZStack {
            // 1. Soft Ambient Halo Glow behind Mascot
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

            // 2. Mascot Body (Curved Egg-Shape Silhouette)
            ZStack {
                // Outer Body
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

                // 3. Cute Cheeks (Blushing)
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

                // 4. Large Expressive Eye Centerpiece
                eyeCenterpiece

                // 5. Mouth / Expression Line
                mouthExpression
                    .offset(y: size * 0.28)
            }
            .frame(width: size, height: size * 0.96)
            .scaleEffect(reduceMotion ? 1.0 : vm.breathScale)
            .offset(y: reduceMotion ? 0.0 : vm.bounceOffset)

            // 6. Accessories / State Overlays (Stars for celebrating, Zzz for sleepy)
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
        switch currentMood {
        case .idle:
            return PlayfulColor.skyBlue
        case .encouraging:
            return PlayfulColor.mintGreen
        case .celebrating:
            return PlayfulColor.sunflower
        case .sleepy:
            return PlayfulColor.grape
        }
    }

    // MARK: - Central Eye Component
    private var eyeCenterpiece: some View {
        ZStack {
            // Sclera (Eye White)
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.64, height: size * 0.64)
                .shadow(color: Color.black.opacity(0.08), radius: 3, x: 0, y: 2)

            if vm.isBlinking || currentMood == .sleepy {
                // Closed Eye (Curved happy arch or relaxed line)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.44, y: 0),
                        control: CGPoint(x: size * 0.22, y: currentMood == .sleepy ? size * 0.08 : -size * 0.14)
                    )
                }
                .stroke(
                    PlayfulColor.slateText,
                    style: StrokeStyle(lineWidth: max(2.5, size * 0.05), lineCap: .round)
                )
                .frame(width: size * 0.44, height: size * 0.1)
                .offset(y: -size * 0.02)
            } else if currentMood == .celebrating {
                // Happy squinted crescent eye (^ ^)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.46, y: 0),
                        control: CGPoint(x: size * 0.23, y: -size * 0.18)
                    )
                }
                .stroke(
                    PlayfulColor.slateText,
                    style: StrokeStyle(lineWidth: max(3.0, size * 0.06), lineCap: .round)
                )
                .frame(width: size * 0.46, height: size * 0.12)
                .offset(y: -size * 0.02)
            } else {
                // Open Expressive Eye with Iris & Catchlights
                ZStack {
                    // Iris ring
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

                    // Pupil
                    Circle()
                        .fill(PlayfulColor.slateText)
                        .frame(width: size * 0.24, height: size * 0.24)

                    // Big Gloss Catchlight (top right)
                    Circle()
                        .fill(Color.white)
                        .frame(width: size * 0.11, height: size * 0.11)
                        .offset(x: size * 0.06, y: -size * 0.06)

                    // Tiny Secondary Catchlight (bottom left)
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

    // MARK: - Mouth Expression
    private var mouthExpression: some View {
        Group {
            switch currentMood {
            case .idle:
                // Gentle small smile
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.18, y: 0),
                        control: CGPoint(x: size * 0.09, y: size * 0.08)
                    )
                }
                .stroke(PlayfulColor.slateText.opacity(0.8), style: StrokeStyle(lineWidth: max(2.0, size * 0.035), lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.06)

            case .encouraging:
                // Friendly warm open smile
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(
                        to: CGPoint(x: size * 0.24, y: 0),
                        control: CGPoint(x: size * 0.12, y: size * 0.12)
                    )
                }
                .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.5, size * 0.04), lineCap: .round))
                .frame(width: size * 0.24, height: size * 0.08)

            case .celebrating:
                // Big beaming laugh smile
                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addQuadCurve(
                            to: CGPoint(x: size * 0.26, y: 0),
                            control: CGPoint(x: size * 0.13, y: size * 0.18)
                        )
                        path.closeSubpath()
                    }
                    .fill(PlayfulColor.coral)

                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addQuadCurve(
                            to: CGPoint(x: size * 0.26, y: 0),
                            control: CGPoint(x: size * 0.13, y: size * 0.18)
                        )
                    }
                    .stroke(PlayfulColor.slateText, style: StrokeStyle(lineWidth: max(2.2, size * 0.04), lineCap: .round))
                }
                .frame(width: size * 0.26, height: size * 0.12)

            case .sleepy:
                // Small sleepy "o"
                Circle()
                    .stroke(PlayfulColor.slateText.opacity(0.7), lineWidth: max(1.8, size * 0.03))
                    .frame(width: size * 0.08, height: size * 0.08)
            }
        }
    }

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
