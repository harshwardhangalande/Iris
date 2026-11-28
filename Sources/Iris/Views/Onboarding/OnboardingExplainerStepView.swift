import SwiftUI

private final class ExplainerStepVM: ObservableObject {
    @Published var revealed: Bool = false
}

public struct OnboardingExplainerStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let palette: IrisThemePalette
    @StateObject private var vm = ExplainerStepVM()

    public init(palette: IrisThemePalette) {
        self.palette = palette
    }

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    public var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 6)

            VStack(spacing: 8) {
                Text(OnboardingStrings.explainerTitle)
                    .font(.system(size: 25, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                    .multilineTextAlignment(.center)
                    .onboardingStaggerReveal(appeared: vm.revealed || reduceMotion, order: 0, reduceMotion: reduceMotion)

                Text(OnboardingStrings.explainerSubtitle)
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .onboardingStaggerReveal(appeared: vm.revealed || reduceMotion, order: 1, reduceMotion: reduceMotion)
            }

            Group {
                if reduceMotion {
                    explainerCardsRow(cycleProgress: 0.85, activeStage: 2)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6.0)
                        let stage = Int(t / 2.0) // 0: 20m, 1: 20ft distance, 2: 20s rest
                        let localProgress = (t - Double(stage) * 2.0) / 2.0
                        explainerCardsRow(cycleProgress: localProgress, activeStage: stage)
                    }
                }
            }
            .onboardingStaggerReveal(appeared: vm.revealed || reduceMotion, order: 2, reduceMotion: reduceMotion)

            Spacer(minLength: 6)
        }
        .onAppear {
            vm.revealed = true
        }
    }

    private func explainerCardsRow(cycleProgress: Double, activeStage: Int) -> some View {
        HStack(spacing: 12) {
            // Card 1: Every 20 minutes
            explainerCard(
                isHighlighted: activeStage == 0,
                accent: palette.grape,
                value: OnboardingStrings.cardWorkValue,
                label: OnboardingStrings.cardWorkLabel
            ) {
                ZStack {
                    Circle()
                        .stroke(primaryText.opacity(0.10), lineWidth: 5)
                        .frame(width: 58, height: 58)
                    Circle()
                        .trim(from: 0, to: activeStage == 0 ? min(1.0, max(0.08, cycleProgress)) : 1.0)
                        .stroke(
                            palette.grape,
                            style: StrokeStyle(lineWidth: 5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 58, height: 58)
                    Text("20m")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(primaryText)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Every 20 minutes work cadence")

            // Card 2: Look 20 feet (6m) away
            explainerCard(
                isHighlighted: activeStage == 1,
                accent: palette.secondary,
                value: OnboardingStrings.cardDistanceValue,
                label: OnboardingStrings.cardDistanceLabel
            ) {
                ZStack {
                    let shift = activeStage == 1 ? sin(cycleProgress * .pi) : 0.75
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(primaryText.opacity(0.28), lineWidth: 1.5)
                        .frame(width: 24, height: 18)
                        .offset(x: -18, y: 8)

                    Path { path in
                        path.move(to: CGPoint(x: 18, y: 36))
                        path.addLine(to: CGPoint(x: 56, y: 18))
                    }
                    .stroke(palette.secondary.opacity(0.55), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [3, 3]))

                    Image(systemName: "mountain.2.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.secondary)
                        .scaleEffect(0.88 + CGFloat(shift) * 0.22)
                        .offset(x: 18, y: -10)
                }
                .frame(width: 72, height: 58)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Look roughly 20 feet or 6 metres away")

            // Card 3: Rest for 20 seconds
            explainerCard(
                isHighlighted: activeStage == 2,
                accent: palette.primary,
                value: OnboardingStrings.cardRestValue,
                label: OnboardingStrings.cardRestLabel
            ) {
                ZStack {
                    Circle()
                        .fill(palette.primary.opacity(activeStage == 2 ? 0.16 : 0.08))
                        .frame(width: 56, height: 56)
                    Circle()
                        .trim(from: 0, to: activeStage == 2 ? min(1.0, max(0.08, cycleProgress)) : 1.0)
                        .stroke(
                            palette.primary,
                            style: StrokeStyle(lineWidth: 5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 58, height: 58)
                    Image(systemName: "eye.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(palette.primary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Rest your gaze comfortably for 20 seconds")
        }
    }

    private func explainerCard<Visual: View>(
        isHighlighted: Bool,
        accent: Color,
        value: String,
        label: String,
        @ViewBuilder visual: () -> Visual
    ) -> some View {
        VStack(spacing: 10) {
            visual()
                .frame(height: 62)

            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(isHighlighted ? 0.85 : 0.58))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    isHighlighted ? accent.opacity(0.65) : primaryText.opacity(0.10),
                    lineWidth: isHighlighted ? 1.5 : 0.8
                )
        )
        .scaleEffect((isHighlighted && !reduceMotion) ? 1.02 : 1.0)
        .shadow(color: isHighlighted ? accent.opacity(0.22) : Color.clear, radius: 10, y: 4)
        .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isHighlighted)
    }
}

struct OnboardingExplainerStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingExplainerStepView(palette: IrisColorTheme.biophilicSage.palette)
            .padding()
            .frame(width: 580, height: 420)
            .preferredColorScheme(.dark)
    }
}
