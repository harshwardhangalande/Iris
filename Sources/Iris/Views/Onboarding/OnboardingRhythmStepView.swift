import SwiftUI

private final class RhythmStepAnimVM: ObservableObject {
    @Published var revealed: Bool = false
}

public struct OnboardingRhythmStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var draft: OnboardingDraftSettings
    let palette: IrisThemePalette
    @StateObject private var animVM = RhythmStepAnimVM()

    public init(draft: OnboardingDraftSettings, palette: IrisThemePalette) {
        self.draft = draft
        self.palette = palette
    }

    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    public var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(OnboardingStrings.rhythmTitle)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(primaryText)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 0, reduceMotion: reduceMotion)

                Text(OnboardingStrings.rhythmSubtitle)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 1, reduceMotion: reduceMotion)
            }
            .padding(.top, 4)

            // 1. Discipline Mode (Gentle / Firm default / Strict with confirmation)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ForEach(DisciplineLevel.allCases, id: \.self) { level in
                        disciplineOptionCard(level)
                    }
                }

                if draft.discipline == .strict {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(palette.softAlert)
                                .padding(.top, 1)

                            Text(OnboardingStrings.strictWarning)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(primaryText.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Toggle(isOn: $draft.strictModeAcknowledged) {
                            Text(OnboardingStrings.strictConfirm)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundColor(primaryText)
                        }
                        .toggleStyle(.checkbox)
                        .accessibilityLabel(OnboardingStrings.strictConfirm)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.softAlert.opacity(isDark ? 0.16 : 0.11))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(palette.softAlert.opacity(0.45), lineWidth: 1.0)
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.cardHover, reduceMotion: reduceMotion), value: draft.discipline)
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 2, reduceMotion: reduceMotion)

            // 2. Daily Break Goal + Smart Pause + Start at Login
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Daily break goal")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                        Text("Recommended ~8 restful pauses each day")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundColor(secondaryText)
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        stepperButton(systemName: "minus", accessibilityLabel: "Decrease daily break goal") {
                            if draft.dailyBreakGoal > 1 {
                                HapticFeedbackService.shared.buttonTap()
                                draft.dailyBreakGoal -= 1
                            }
                        }
                        Text("\(draft.dailyBreakGoal)")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(primaryText)
                            .frame(minWidth: 26)
                        stepperButton(systemName: "plus", accessibilityLabel: "Increase daily break goal") {
                            if draft.dailyBreakGoal < 50 {
                                HapticFeedbackService.shared.buttonTap()
                                draft.dailyBreakGoal += 1
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(rowCardBackground)

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Smart Pause")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                        Text("Automatically pauses breaks during calls & screen sharing")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundColor(secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $draft.smartPauseEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        .accessibilityLabel("Smart Pause during meetings and screen sharing")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(rowCardBackground)

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Start Iris at login")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                        Text(OnboardingStrings.loginExplain)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundColor(secondaryText)
                            .lineLimit(2)
                    }
                    Spacer()
                    Toggle("", isOn: $draft.startAtLogin)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        .accessibilityLabel("Start Iris automatically at login")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(rowCardBackground)
            }
            .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 3, reduceMotion: reduceMotion)

            Spacer(minLength: 2)
        }
        .onAppear {
            animVM.revealed = true
        }
    }

    private var rowCardBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(0.60))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(primaryText.opacity(0.08), lineWidth: 0.8)
            )
    }

    private func disciplineOptionCard(_ level: DisciplineLevel) -> some View {
        let isSelected = draft.discipline == level
        let subtitle: String
        switch level {
        case .gentle: subtitle = OnboardingStrings.gentlePlain
        case .firm: subtitle = OnboardingStrings.firmPlain
        case .strict: subtitle = OnboardingStrings.strictPlain
        }
        let accent = level == .strict ? palette.softAlert : palette.primary

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            draft.discipline = level
            if level != .strict {
                draft.strictModeAcknowledged = false
            }
        }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(level.title)
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        .foregroundColor(isSelected ? accent : primaryText)
                    if level == .firm {
                        Text("DEFAULT")
                            .font(.system(size: 7.5, weight: .black, design: .rounded))
                            .foregroundColor(palette.primary)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(palette.primary.opacity(0.16)))
                    }
                    Spacer()
                }
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(3)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(isSelected ? 0.90 : 0.54))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? accent : primaryText.opacity(0.10), lineWidth: isSelected ? 1.6 : 0.8)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(level.title) discipline mode. \(subtitle). \(isSelected ? "Selected" : "")")
    }

    private func stepperButton(systemName: String, accessibilityLabel: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(primaryText)
                .frame(width: 24, height: 24)
                .background(
                    Circle()
                        .fill(primaryText.opacity(0.09))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

struct OnboardingRhythmStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingRhythmStepView(
            draft: OnboardingManager.shared.draft,
            palette: IrisColorTheme.biophilicSage.palette
        )
        .padding()
        .frame(width: 580, height: 420)
        .preferredColorScheme(.dark)
    }
}
