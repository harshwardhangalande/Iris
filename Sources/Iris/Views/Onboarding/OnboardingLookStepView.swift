import SwiftUI

private final class LookStepAnimVM: ObservableObject {
    @Published var revealed: Bool = false
    @Published var hoveredStyle: IrisUIStyle? = nil
    @Published var hoveredTheme: IrisColorTheme? = nil
    @Published var ripplingTheme: IrisColorTheme? = nil
    @Published var rippleScale: CGFloat = 0.6
    @Published var rippleOpacity: Double = 0.0

    func triggerSwatchRipple(for theme: IrisColorTheme, reduceMotion: Bool) {
        guard !reduceMotion else { return }
        ripplingTheme = theme
        rippleScale = 0.55
        rippleOpacity = 0.65
        withAnimation(OnboardingMotionTokens.swatchRipple) {
            rippleScale = 1.75
            rippleOpacity = 0.0
        }
    }
}

public struct OnboardingLookStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var manager: OnboardingManager
    @ObservedObject var draft: OnboardingDraftSettings
    @StateObject private var animVM = LookStepAnimVM()

    public init(manager: OnboardingManager, draft: OnboardingDraftSettings) {
        self.manager = manager
        self.draft = draft
    }

    private var palette: IrisThemePalette { draft.colorTheme.palette }
    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    public var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 4)

            VStack(spacing: 6) {
                Text(OnboardingStrings.lookTitle)
                    .font(.system(size: 25, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 0, reduceMotion: reduceMotion)

                Text(OnboardingStrings.lookSubtitle)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 1, reduceMotion: reduceMotion)
            }

            // Style Switcher Cards: Playful (Tactile 3D) vs Classic (Liquid Glass)
            HStack(spacing: 12) {
                styleCard(
                    style: .playful,
                    title: "Playful · Tactile 3D",
                    caption: "Raised buttons, sparkles & energetic springs"
                ) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(colors: [palette.primary, palette.primaryBevel], startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 78, height: 22)
                        .overlay(
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9, weight: .bold))
                                Text("Rest")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                            }
                            .foregroundColor(.white)
                        )
                        .shadow(color: palette.primaryBevel, radius: 0, y: 2.5)
                }

                styleCard(
                    style: .classic,
                    title: "Classic · Liquid Glass",
                    caption: "Frosted minimalism & gentle translucent edges"
                ) {
                    Capsule(style: .continuous)
                        .fill(primaryText.opacity(isDark ? 0.14 : 0.08))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(primaryText.opacity(0.24), lineWidth: 0.9)
                        )
                        .frame(width: 78, height: 22)
                        .overlay(
                            Text("Rest")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(primaryText)
                        )
                }
            }
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 2, reduceMotion: reduceMotion)

            // Palette Swatches with Ripple Feedback
            VStack(alignment: .leading, spacing: 8) {
                Text("Color palette")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(secondaryText)

                HStack(spacing: 10) {
                    ForEach(IrisColorTheme.allCases) { theme in
                        themeSwatch(theme)
                    }
                }
            }
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 3, reduceMotion: reduceMotion)

            Spacer(minLength: 4)
        }
        .onAppear {
            animVM.revealed = true
        }
    }

    private func styleCard<PreviewVisual: View>(
        style: IrisUIStyle,
        title: String,
        caption: String,
        @ViewBuilder preview: () -> PreviewVisual
    ) -> some View {
        let isSelected = draft.uiStyle == style
        let isHovered = animVM.hoveredStyle == style

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            AudioPlayerService.shared.playTactilePop()
            manager.previewLook(style: style)
        }) {
            VStack(spacing: 10) {
                HStack {
                    Spacer()
                    ZStack {
                        Circle()
                            .strokeBorder(primaryText.opacity(0.22), lineWidth: 1.2)
                            .frame(width: 18, height: 18)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundColor(palette.primary)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isSelected)
                }

                preview()
                    .frame(height: 30)

                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                    Text(caption)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(isSelected ? 0.90 : 0.56))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.primary : primaryText.opacity(isHovered ? 0.25 : 0.12),
                        lineWidth: isSelected ? 1.8 : 0.9
                    )
            )
            .scaleEffect((isHovered || isSelected) && !reduceMotion ? 1.02 : 1.0)
            .shadow(color: isSelected ? palette.primary.opacity(0.20) : Color.clear, radius: 10, y: 4)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isSelected)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            animVM.hoveredStyle = hovering ? style : (animVM.hoveredStyle == style ? nil : animVM.hoveredStyle)
        }
        .accessibilityLabel("\(title). \(caption). \(isSelected ? "Selected" : "Not selected")")
    }

    private func themeSwatch(_ theme: IrisColorTheme) -> some View {
        let isSelected = draft.colorTheme == theme
        let isHovered = animVM.hoveredTheme == theme
        let tp = theme.palette

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            AudioPlayerService.shared.playTinyWinChime(step: isSelected ? 2 : 3)
            animVM.triggerSwatchRipple(for: theme, reduceMotion: reduceMotion)
            manager.previewLook(theme: theme)
        }) {
            HStack(spacing: 8) {
                ZStack {
                    if animVM.ripplingTheme == theme && animVM.rippleOpacity > 0.01 {
                        Circle()
                            .stroke(tp.primary.opacity(animVM.rippleOpacity), lineWidth: 2)
                            .frame(width: 24, height: 24)
                            .scaleEffect(animVM.rippleScale)
                    }
                    Circle()
                        .fill(
                            LinearGradient(colors: [tp.primary, tp.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .frame(width: 22, height: 22)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.55), lineWidth: 1.0)
                        )
                }
                .frame(width: 26, height: 26)

                Text(theme.shortTitle)
                    .font(.system(size: 11.5, weight: isSelected ? .heavy : .semibold, design: .rounded))
                    .foregroundColor(primaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(isSelected ? 0.90 : 0.56))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? tp.primary : primaryText.opacity(isHovered ? 0.24 : 0.11), lineWidth: isSelected ? 1.6 : 0.8)
            )
            .scaleEffect(isHovered && !reduceMotion ? 1.02 : 1.0)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isSelected)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            animVM.hoveredTheme = hovering ? theme : (animVM.hoveredTheme == theme ? nil : animVM.hoveredTheme)
        }
        .accessibilityLabel("\(theme.title) color palette. \(isSelected ? "Selected" : "Tap to preview")")
    }
}

struct OnboardingLookStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingLookStepView(
            manager: OnboardingManager.shared,
            draft: OnboardingManager.shared.draft
        )
        .padding()
        .frame(width: 580, height: 420)
        .preferredColorScheme(.dark)
    }
}
