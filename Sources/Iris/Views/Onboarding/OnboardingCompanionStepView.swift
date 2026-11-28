import SwiftUI

private final class CompanionStepAnimVM: ObservableObject {
    @Published var revealed: Bool = false
    @Published var hoveredCharacter: MascotCharacter? = nil
}

public struct OnboardingCompanionStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var draft: OnboardingDraftSettings
    let palette: IrisThemePalette
    let catalog: [OnboardingCompanionDescriptor]

    @StateObject private var animVM = CompanionStepAnimVM()

    public init(
        draft: OnboardingDraftSettings,
        palette: IrisThemePalette,
        catalog: [OnboardingCompanionDescriptor] = OnboardingCompanionDescriptor.catalog
    ) {
        self.draft = draft
        self.palette = palette
        self.catalog = catalog
    }

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    private var activeDescriptor: OnboardingCompanionDescriptor {
        let target = animVM.hoveredCharacter ?? draft.activeMascot
        return catalog.first(where: { $0.character == target }) ?? catalog[0]
    }

    public var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 4)

            VStack(spacing: 6) {
                Text(OnboardingStrings.companionTitle)
                    .font(.system(size: 25, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 0, reduceMotion: reduceMotion)

                Text(OnboardingStrings.companionSubtitle)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 1, reduceMotion: reduceMotion)
            }

            HStack(spacing: 9) {
                ForEach(catalog) { descriptor in
                    companionCard(descriptor)
                }
            }
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 2, reduceMotion: reduceMotion)

            // One-line vibe preview updates smoothly for hovered/selected companion
            HStack(spacing: 8) {
                Text(activeDescriptor.hintTag.uppercased())
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(palette.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(palette.primary.opacity(0.15)))

                Text(activeDescriptor.vibeLine)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(primaryText.opacity(0.88))
                    .lineLimit(2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(primaryText.opacity(0.08), lineWidth: 0.8)
            )
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: activeDescriptor.character)
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 3, reduceMotion: reduceMotion)

            Spacer(minLength: 4)
        }
        .onAppear {
            animVM.revealed = true
        }
    }

    private func companionCard(_ descriptor: OnboardingCompanionDescriptor) -> some View {
        let character = descriptor.character
        let isSelected = draft.activeMascot == character
        let isHovered = animVM.hoveredCharacter == character
        let cardMood: MascotMood = isSelected ? .celebrating : (isHovered ? .encouraging : .idle)

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            AudioPlayerService.shared.playTinyWinChime(step: 3)
            draft.activeMascot = character
        }) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    IrisMascotView(size: 56, mood: cardMood, character: character)
                        .frame(width: 66, height: 66)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(palette.primary)
                            .background(Circle().fill(isDark ? palette.darkElevated : .white).padding(1))
                            .transition(.scale.combined(with: .opacity))
                    }
                }

                Text(character.name)
                    .font(.system(size: 12.5, weight: isSelected ? .heavy : .semibold, design: .rounded))
                    .foregroundColor(isSelected ? primaryText : secondaryText)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(isSelected ? 0.90 : 0.56))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.primary : primaryText.opacity(isHovered ? 0.28 : 0.11),
                        lineWidth: isSelected ? 1.8 : 0.8
                    )
            )
            .scaleEffect((isHovered || isSelected) && !reduceMotion ? 1.03 : 1.0)
            .shadow(color: isSelected ? palette.primary.opacity(0.22) : Color.clear, radius: 10, y: 4)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isSelected)
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            animVM.hoveredCharacter = hovering ? character : (animVM.hoveredCharacter == character ? nil : animVM.hoveredCharacter)
            if hovering {
                HapticFeedbackService.shared.wellnessAlert()
            }
        }
        .accessibilityLabel("\(character.title). \(descriptor.vibeLine). \(isSelected ? "Selected" : "Tap to pick")")
    }
}

struct OnboardingCompanionStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingCompanionStepView(
            draft: OnboardingManager.shared.draft,
            palette: IrisColorTheme.biophilicSage.palette
        )
        .padding()
        .frame(width: 580, height: 420)
        .preferredColorScheme(.dark)
    }
}
