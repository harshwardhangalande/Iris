import SwiftUI

private final class WelcomeHeroAnimVM: ObservableObject {
    @Published var logoScale: CGFloat = 0.84
    @Published var logoOpacity: Double = 0.0
    @Published var logoBlur: CGFloat = 5.0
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
            logoScale = 1.0
            logoOpacity = 1.0
            logoBlur = 0.0
            glowStrength = 1.0
            textRevealed = true
            return
        }

        logoScale = 0.86
        logoOpacity = 0.0
        logoBlur = 5.0
        glowStrength = 0.15
        textRevealed = false

        let step1 = DispatchWorkItem { [weak self] in
            guard let self else { return }
            withAnimation(OnboardingMotionTokens.irisWake) {
                self.logoScale = 1.0
                self.logoOpacity = 1.0
                self.logoBlur = 0.0
                self.glowStrength = 1.0
            }
            withAnimation(OnboardingMotionTokens.staggerReveal) {
                self.textRevealed = true
            }
        }
        scheduledWork.append(step1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04, execute: step1)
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
                .accessibilityLabel("Iris application icon")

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
            .glassPrimaryButton(cornerRadius: PlayfulRadius.pill, horizontalPadding: 22, verticalPadding: 10)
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
            // Luminous ambient backdrop matching palette around app logo
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.grape.opacity(0.28 * vm.glowStrength),
                            palette.secondary.opacity(0.16 * vm.glowStrength),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 88
                    )
                )
                .frame(width: 176, height: 176)

            OnboardingAppLogoView(size: 102, cornerRadius: 24, palette: palette)
                .shadow(color: palette.grape.opacity(0.25 * vm.glowStrength), radius: 18, y: 8)
                .shadow(color: Color.black.opacity(0.32 * vm.glowStrength), radius: 14, y: 6)
                .scaleEffect(reduceMotion ? 1.0 : vm.logoScale)
                .opacity(reduceMotion ? 1.0 : vm.logoOpacity)
                .blur(radius: reduceMotion ? 0.0 : vm.logoBlur)
        }
        .frame(width: 152, height: 132)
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
