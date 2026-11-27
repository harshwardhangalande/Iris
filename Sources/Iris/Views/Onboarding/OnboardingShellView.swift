import SwiftUI

private final class OnboardingAmbientVM: ObservableObject {
    @Published var phaseActive: Bool = false
    @Published var appeared: Bool = false
    @Published var goingForward: Bool = true
    @Published var previousStepIndex: Int = 1
}

public struct OnboardingShellView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var manager: OnboardingManager
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var animVM = OnboardingAmbientVM()
    @Namespace private var irisHeroNamespace

    public init(manager: OnboardingManager = .shared) {
        self.manager = manager
    }

    private var palette: IrisThemePalette {
        settings.colorTheme.palette
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    private var primaryText: Color {
        isDark ? palette.darkInk : palette.lightInk
    }

    private var secondaryText: Color {
        isDark ? palette.darkInk.opacity(0.66) : palette.lightInk.opacity(0.62)
    }

    public var body: some View {
        ZStack {
            // Subtle palette-matched Aurora + gentle wave backdrop (runs only while open)
            ambientBackdrop

            VStack(spacing: 0) {
                headerChrome
                    .padding(.horizontal, 24)
                    .padding(.top, 18)

                stepContentArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 28)

                if manager.currentStep != .welcome {
                    footerChrome
                        .padding(.horizontal, 24)
                        .padding(.bottom, 18)
                } else {
                    Spacer().frame(height: 16)
                }
            }

            #if DEBUG
            debugStepJumperPill
            #endif
        }
        .frame(width: 580, height: 500)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill((isDark ? palette.darkSurface : palette.lightSurface).opacity(settings.uiStyle == .classic ? 0.56 : 0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.20 : 0.65),
                            palette.primary.opacity(0.24),
                            Color.white.opacity(isDark ? 0.08 : 0.25)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .scaleEffect(animVM.appeared || reduceMotion ? 1.0 : 0.94)
        .opacity(animVM.appeared || reduceMotion ? 1.0 : 0.0)
        .onAppear {
            if !reduceMotion {
                withAnimation(OnboardingMotionTokens.windowEntrance) {
                    animVM.appeared = true
                }
                animVM.phaseActive = true
            } else {
                animVM.appeared = true
                animVM.phaseActive = false
            }
        }
        .onDisappear {
            animVM.phaseActive = false
        }
        .onChange(of: manager.currentStep) { newValue in
            animVM.goingForward = newValue.rawValue >= animVM.previousStepIndex
            animVM.previousStepIndex = newValue.rawValue
        }
        .alert(OnboardingStrings.skipAlertTitle, isPresented: $manager.isShowingSkipConfirmation) {
            Button(OnboardingStrings.skipAlertConfirm, role: .destructive) {
                manager.confirmSkip()
            }
            Button(OnboardingStrings.skipAlertCancel, role: .cancel) {}
        } message: {
            Text(OnboardingStrings.skipAlertBody)
        }
    }

    // MARK: - Subtle Reused Aurora Backdrop (Feather-Stopped Gradients, Zero Costly Blur Pass)
    private var ambientBackdrop: some View {
        ZStack {
            RadialGradient(
                colors: [
                    palette.primary.opacity(isDark ? 0.22 : 0.14),
                    palette.grape.opacity(isDark ? 0.10 : 0.06),
                    Color.clear
                ],
                center: animVM.phaseActive && !reduceMotion ? .topLeading : .topTrailing,
                startRadius: 20,
                endRadius: 420
            )
            .animation(
                reduceMotion ? nil : .easeInOut(duration: OnboardingMotionTokens.ambientCycleDuration).repeatForever(autoreverses: true),
                value: animVM.phaseActive
            )

            RadialGradient(
                colors: [
                    palette.secondary.opacity(isDark ? 0.16 : 0.10),
                    palette.sky.opacity(isDark ? 0.08 : 0.05),
                    Color.clear
                ],
                center: animVM.phaseActive && !reduceMotion ? .bottomTrailing : .bottomLeading,
                startRadius: 20,
                endRadius: 440
            )
            .animation(
                reduceMotion ? nil : .easeInOut(duration: OnboardingMotionTokens.ambientCycleDuration + 2.5).repeatForever(autoreverses: true),
                value: animVM.phaseActive
            )
        }
        .allowsHitTesting(false)
    }

    // MARK: - Header Chrome
    private var headerChrome: some View {
        HStack {
            ZStack(alignment: .leading) {
                if manager.currentStep != .welcome {
                    OnboardingCornerEmblem(palette: palette, size: 26)
                        .matchedGeometryEffect(id: "irisHero", in: irisHeroNamespace)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 68, alignment: .leading)

            Spacer()

            // Animated capsule step progress dots
            HStack(spacing: 6) {
                ForEach(OnboardingStep.allCases) { step in
                    let isActive = step == manager.currentStep
                    let isCompleted = step.rawValue < manager.currentStep.rawValue
                    Capsule(style: .continuous)
                        .fill(
                            isActive
                                ? palette.primary
                                : (isCompleted ? palette.primary.opacity(0.45) : primaryText.opacity(0.14))
                        )
                        .frame(width: isActive ? 22 : 6, height: 6)
                        .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.progressDot, reduceMotion: reduceMotion), value: manager.currentStep)
                        .accessibilityLabel("\(step.shortLabel), step \(step.rawValue) of \(OnboardingStep.allCases.count)")
                }
            }

            Spacer()

            HStack {
                Spacer()
                Button(action: {
                    manager.requestSkipWithConfirmation()
                }) {
                    Text(OnboardingStrings.skip)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip onboarding tour")
            }
            .frame(width: 68, alignment: .trailing)
        }
    }

    // MARK: - Animated Step Router
    @ViewBuilder
    private var stepContentArea: some View {
        let stepTransition: AnyTransition = reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: animVM.goingForward ? .trailing : .leading)
                    .combined(with: .opacity),
                removal: .move(edge: animVM.goingForward ? .leading : .trailing)
                    .combined(with: .opacity)
            )

        Group {
            switch manager.currentStep {
            case .welcome:
                OnboardingWelcomeStepView(
                    palette: palette,
                    irisNamespace: irisHeroNamespace,
                    onGetStarted: { manager.goNext() }
                )
            case .howItWorks:
                OnboardingExplainerStepView(palette: palette)
            case .chooseLook:
                OnboardingLookStepView(manager: manager, draft: manager.draft)
            case .companion:
                OnboardingCompanionStepView(draft: manager.draft, palette: palette)
            case .rhythm:
                OnboardingRhythmStepView(draft: manager.draft, palette: palette)
            case .findIris:
                OnboardingFindAndFinaleStepView(manager: manager, draft: manager.draft)
            }
        }
        .id(manager.currentStep)
        .transition(stepTransition)
        .animation(OnboardingMotionTokens.transition(OnboardingMotionTokens.stepTransition, reduceMotion: reduceMotion), value: manager.currentStep)
    }

    // MARK: - Footer Navigation Bar
    private var footerChrome: some View {
        HStack {
            if manager.currentStep.previous != nil {
                Button(action: { manager.goBack() }) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                        Text(OnboardingStrings.back)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(secondaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                            .fill(primaryText.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Go back to previous step")
            }

            Spacer()

            if manager.currentStep != .findIris {
                Button(action: { manager.goNext() }) {
                    HStack(spacing: 6) {
                        Text(OnboardingStrings.next)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .frame(minWidth: 112)
                }
                .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.5)
                .disabled(!manager.canAdvanceFromCurrentStep)
                .opacity(manager.canAdvanceFromCurrentStep ? 1.0 : 0.5)
                .accessibilityLabel("Continue to next step")
            }
        }
    }

    #if DEBUG
    private var debugStepJumperPill: some View {
        VStack {
            Spacer()
            HStack(spacing: 4) {
                Text("DEBUG")
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .foregroundColor(secondaryText)
                ForEach(OnboardingStep.allCases) { step in
                    Button("\(step.rawValue)") {
                        manager.goToStep(step)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(manager.currentStep == step ? .white : secondaryText)
                    .frame(width: 18, height: 18)
                    .background(
                        Circle()
                            .fill(manager.currentStep == step ? palette.primary : primaryText.opacity(0.08))
                    )
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.18)))
            .padding(.bottom, 10)
        }
        .allowsHitTesting(true)
    }
    #endif
}

// MARK: - Compact Shared Iris Emblem (Corner & Placeholder Morph Target)
public struct OnboardingCornerEmblem: View {
    let palette: IrisThemePalette
    let size: CGFloat

    public init(palette: IrisThemePalette, size: CGFloat = 26) {
        self.palette = palette
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(
                    LinearGradient(colors: [palette.grape, palette.grapeBevel], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1.8, size * 0.08)
                )
                .frame(width: size, height: size)

            Circle()
                .stroke(
                    LinearGradient(colors: [palette.secondary, palette.secondaryBevel], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1.6, size * 0.075)
                )
                .frame(width: size * 0.72, height: size * 0.72)

            Circle()
                .stroke(
                    LinearGradient(colors: [palette.primary, palette.sky], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1.4, size * 0.07)
                )
                .frame(width: size * 0.46, height: size * 0.46)

            Circle()
                .fill(palette.darkSurface)
                .frame(width: size * 0.25, height: size * 0.25)
                .overlay(
                    Circle()
                        .fill(Color.white.opacity(0.82))
                        .frame(width: max(1.5, size * 0.08), height: max(1.5, size * 0.08))
                        .offset(x: -size * 0.04, y: -size * 0.04)
                )
        }
    }
}

struct OnboardingShellView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingShellView(manager: OnboardingManager.shared)
            .preferredColorScheme(.dark)
    }
}
