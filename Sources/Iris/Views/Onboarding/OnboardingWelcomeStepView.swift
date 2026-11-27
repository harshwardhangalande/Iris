import SwiftUI

private final class WelcomeHeroAnimVM: ObservableObject {
    @Published var lidOpenness: CGFloat = 0.04
    @Published var outerRingProgress: CGFloat = 0.0
    @Published var middleRingProgress: CGFloat = 0.0
    @Published var innerRingProgress: CGFloat = 0.0
    @Published var glowStrength: CGFloat = 0.0
    @Published var textRevealed: Bool = false
    private var scheduledWork: [DispatchWorkItem] = []

    deinit {
        cancelScheduled()
    }

    func cancelScheduled() {
        for item in scheduledWork {
            item.cancel()
        }
        scheduledWork.removeAll()
    }

    func triggerWake(reduceMotion: Bool) {
        cancelScheduled()
        if reduceMotion {
            lidOpenness = 1.0
            outerRingProgress = 1.0
            middleRingProgress = 1.0
            innerRingProgress = 1.0
            glowStrength = 1.0
            textRevealed = true
            return
        }

        lidOpenness = 0.05
        outerRingProgress = 0.0
        middleRingProgress = 0.0
        innerRingProgress = 0.0
        glowStrength = 0.1
        textRevealed = false

        let wake: [(TimeInterval, () -> Void)] = [
            (0.04, { [weak self] in
                guard let self else { return }
                withAnimation(OnboardingMotionTokens.irisWake) {
                    self.lidOpenness = 1.0
                    self.glowStrength = 1.0
                }
                withAnimation(OnboardingMotionTokens.staggerReveal) {
                    self.textRevealed = true
                }
            }),
            (0.12, { [weak self] in
                withAnimation(OnboardingMotionTokens.irisWake) {
                    self?.outerRingProgress = 1.0
                }
            }),
            (0.20, { [weak self] in
                withAnimation(OnboardingMotionTokens.irisWake) {
                    self?.middleRingProgress = 1.0
                }
            }),
            (0.28, { [weak self] in
                withAnimation(OnboardingMotionTokens.irisWake) {
                    self?.innerRingProgress = 1.0
                }
            })
        ]

        for (delay, block) in wake {
            let item = DispatchWorkItem(block: block)
            scheduledWork.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }
}

public struct OnboardingWelcomeStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let palette: IrisThemePalette
    let irisNamespace: Namespace.ID
    let onGetStarted: () -> Void

    @StateObject private var vm = WelcomeHeroAnimVM()

    public init(
        palette: IrisThemePalette,
        irisNamespace: Namespace.ID,
        onGetStarted: @escaping () -> Void
    ) {
        self.palette = palette
        self.irisNamespace = irisNamespace
        self.onGetStarted = onGetStarted
    }

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    public var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 6)

            heroIrisWakeGraphic
                .matchedGeometryEffect(id: "irisHero", in: irisNamespace)
                .accessibilityLabel("Iris animated eye emblem")

            VStack(spacing: 8) {
                Text(OnboardingStrings.welcomeTitle)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                    .onboardingStaggerReveal(appeared: vm.textRevealed || reduceMotion, order: 1, reduceMotion: reduceMotion)

                Text(OnboardingStrings.welcomeTagline)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
                    .onboardingStaggerReveal(appeared: vm.textRevealed || reduceMotion, order: 2, reduceMotion: reduceMotion)
            }

            // Primary CTA must stay usable immediately (~<=1.2s total entrance)
            Button(action: {
                HapticFeedbackService.shared.buttonTap()
                AudioPlayerService.shared.playTactilePop()
                onGetStarted()
            }) {
                HStack(spacing: 8) {
                    Text(OnboardingStrings.getStarted)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .frame(minWidth: 168)
            }
            .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.5)
            .padding(.top, 6)
            .accessibilityLabel("Get started with Iris setup")

            Spacer(minLength: 8)
        }
        .onAppear {
            vm.triggerWake(reduceMotion: reduceMotion)
        }
        .onDisappear {
            vm.cancelScheduled()
        }
    }

    private var heroIrisWakeGraphic: some View {
        ZStack {
            // Soft outer halo behind open eye
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.primary.opacity(0.28 * vm.glowStrength),
                            palette.grape.opacity(0.14 * vm.glowStrength),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 18,
                        endRadius: 96
                    )
                )
                .frame(width: 192, height: 192)

            ZStack {
                // Faint iris radial fiber texture (code-drawn via Canvas)
                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    let innerR = size.width * 0.14
                    let outerR = size.width * 0.45
                    let fiberCount = 32
                    for i in 0..<fiberCount {
                        let angle = (Double(i) / Double(fiberCount)) * Double.pi * 2.0
                        let p1 = CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR)
                        let p2 = CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR)
                        var line = Path()
                        line.move(to: p1)
                        line.addLine(to: p2)
                        let tint = (i % 3 == 0) ? palette.grape : (i % 2 == 0 ? palette.primary : palette.secondary)
                        context.stroke(line, with: .color(tint.opacity(isDark ? 0.18 : 0.14)), lineWidth: 1.0)
                    }
                }
                .frame(width: 96, height: 96)

                // Outer Violet Ring (Score palette)
                Circle()
                    .stroke(primaryText.opacity(0.08), lineWidth: 5)
                    .frame(width: 90, height: 90)
                Circle()
                    .trim(from: 0, to: vm.outerRingProgress)
                    .stroke(
                        LinearGradient(colors: [palette.grape, palette.grapeBevel], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 5.0, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 90, height: 90)

                // Middle Amber Ring (Compliance palette)
                Circle()
                    .stroke(primaryText.opacity(0.07), lineWidth: 4.5)
                    .frame(width: 72, height: 72)
                Circle()
                    .trim(from: 0, to: vm.middleRingProgress)
                    .stroke(
                        LinearGradient(colors: [palette.secondary, palette.secondaryBevel], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 72, height: 72)

                // Inner Emerald/Sky Ring (Habits palette)
                Circle()
                    .stroke(primaryText.opacity(0.06), lineWidth: 4)
                    .frame(width: 54, height: 54)
                Circle()
                    .trim(from: 0, to: vm.innerRingProgress)
                    .stroke(
                        LinearGradient(colors: [palette.primary, palette.sky], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 4.0, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 54, height: 54)

                // Central Living Pupil with crisp dual specular catchlights
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [palette.darkElevated, Color.black.opacity(0.95)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 18
                        )
                    )
                    .frame(width: 30, height: 30)
                    .overlay(
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.88))
                                .frame(width: 6, height: 6)
                                .offset(x: -5, y: -5)
                            Circle()
                                .fill(Color.white.opacity(0.55))
                                .frame(width: 3, height: 3)
                                .offset(x: 4.5, y: 4.5)
                        }
                    )
            }
            .frame(width: 164, height: 132)
            .clipShape(IrisEyelidApertureShape(openness: vm.lidOpenness))
            .overlay(
                IrisEyelidApertureShape(openness: vm.lidOpenness)
                    .stroke(palette.primary.opacity(isDark ? 0.34 : 0.25), lineWidth: 1.5)
            )
        }
        .frame(width: 174, height: 140)
    }
}

struct OnboardingWelcomeStepView_Previews: PreviewProvider {
    @Namespace static var ns
    static var previews: some View {
        OnboardingWelcomeStepView(
            palette: IrisColorTheme.biophilicSage.palette,
            irisNamespace: ns,
            onGetStarted: {}
        )
        .padding()
        .frame(width: 580, height: 420)
        .preferredColorScheme(.dark)
    }
}
