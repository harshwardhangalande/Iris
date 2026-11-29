import SwiftUI
import Combine

private final class FindAndFinaleAnimVM: ObservableObject {
    @Published var revealed: Bool = false
    @Published var sparkleBurst: CGFloat = 0.0
    @Published var visibility: MenuBarStatusVisibility = .hidden
    @Published var highlightPulse: Bool = false
}

public struct OnboardingFindAndFinaleStepView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var manager: OnboardingManager
    @ObservedObject var draft: OnboardingDraftSettings
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var animVM = FindAndFinaleAnimVM()

    private let timerCheck = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    public init(manager: OnboardingManager, draft: OnboardingDraftSettings) {
        self.manager = manager
        self.draft = draft
    }

    private var palette: IrisThemePalette { draft.colorTheme.palette }
    private var isDark: Bool { colorScheme == .dark }
    private var primaryText: Color { isDark ? palette.darkInk : palette.lightInk }
    private var secondaryText: Color { primaryText.opacity(0.66) }

    private var isCrowdedOrHidden: Bool {
        switch animVM.visibility {
        case .visible: return false
        case .behindNotchOrOverflow, .hidden: return true
        }
    }

    public var body: some View {
        ZStack {
            if !reduceMotion && animVM.sparkleBurst > 0.01 && animVM.sparkleBurst < 0.99 {
                finaleSparkleLayer
                    .allowsHitTesting(false)
            }

            VStack(spacing: 14) {
                Spacer(minLength: 2)

                VStack(spacing: 6) {
                    Text(OnboardingStrings.findTitle)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(primaryText)
                        .multilineTextAlignment(.center)
                        .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 0, reduceMotion: reduceMotion)

                    Text(isCrowdedOrHidden ? OnboardingStrings.findSubtitleCrowded : OnboardingStrings.findSubtitleVisible)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 440)
                        .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 1, reduceMotion: reduceMotion)
                }

                // Menu Bar Location Visual Card (Live StatusItem readout + Notch/Overflow fallback)
                menuBarGuidanceCard
                    .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 2, reduceMotion: reduceMotion)

                // Finale CTA Deck: Try 5-second Demo Break + Start First Countdown
                VStack(spacing: 10) {
                    if let note = manager.lastDemoMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11))
                                .foregroundColor(palette.primary)
                            Text(note)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(palette.primary)
                        }
                    } else {
                        Text(OnboardingStrings.finaleReadyBanner)
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundColor(secondaryText)
                    }

                    HStack(spacing: 12) {
                        Button(action: {
                            HapticFeedbackService.shared.buttonTap()
                            manager.runDemoBreak()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 12.5))
                                Text(OnboardingStrings.tryDemoBreak)
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(primaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.pill, style: .continuous)
                                    .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(0.85))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.pill, style: .continuous)
                                    .strokeBorder(palette.primary.opacity(0.42), lineWidth: 1.1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Try a 5-second demo break overlay")

                        Button(action: {
                            manager.finishOnboarding()
                        }) {
                            HStack(spacing: 7) {
                                Text(OnboardingStrings.startTimer)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 11.5, weight: .bold))
                            }
                            .frame(minWidth: 128)
                        }
                        .glassPrimaryButton(cornerRadius: PlayfulRadius.pill, horizontalPadding: 18, verticalPadding: 9)
                        .accessibilityLabel("Finish setup and start first countdown")
                    }
                }
                .onboardingStaggerReveal(appeared: animVM.revealed || reduceMotion, order: 3, reduceMotion: reduceMotion)

                Spacer(minLength: 2)
            }
        }
        .onAppear {
            animVM.revealed = true
            animVM.visibility = MenuBarManager.shared.statusItemVisibility()
            MenuBarSpotlightController.shared.beginSpotlight()
            if !reduceMotion {
                animVM.sparkleBurst = 0.0
                animVM.highlightPulse = false
                withAnimation(.spring(response: 0.9, dampingFraction: 0.7)) {
                    animVM.sparkleBurst = 1.0
                }
                animVM.highlightPulse = true
            }
        }
        .onReceive(timerCheck) { _ in
            animVM.visibility = MenuBarManager.shared.statusItemVisibility()
        }
    }

    private var menuBarGuidanceCard: some View {
        VStack(spacing: 10) {
            // Real Finder home-screen macOS menu bar screenshot with pulsing beacon on the actual Iris logo
            Group {
                if let barImage = OnboardingResourceLoader.finderMenuBarImage() {
                    let irisCenterRatio: CGFloat = 0.4382
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        let iconX = w * irisCenterRatio

                        ZStack {
                            Color.black
                            Image(nsImage: barImage)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(width: w, height: h)

                            // Live pulsing spotlight ring centered directly over the real Iris menu bar emblem
                            Circle()
                                .stroke(palette.primary, lineWidth: 1.8)
                                .frame(width: 24, height: 19)
                                .scaleEffect((animVM.highlightPulse && !reduceMotion) ? 1.24 : 0.95)
                                .opacity((animVM.highlightPulse && !reduceMotion) ? 0.45 : 0.95)
                                .position(x: iconX, y: h * 0.5)
                                .animation(
                                    reduceMotion ? nil : .easeInOut(duration: 1.15).repeatForever(autoreverses: true),
                                    value: animVM.highlightPulse
                                )

                            Circle()
                                .stroke(palette.primary.opacity(0.9), lineWidth: 1.4)
                                .frame(width: 19, height: 16)
                                .position(x: iconX, y: h * 0.5)
                        }
                    }
                    .aspectRatio(barImage.size.width / max(1, barImage.size.height), contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8)
                    )
                    .shadow(color: Color.black.opacity(0.25), radius: 6, y: 2)
                }
            }
            .accessibilityLabel("macOS Finder menu bar screenshot showing the Iris icon on the right")

            HStack(spacing: 10) {
                switch animVM.visibility {
                case .visible(_, let screen):
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(palette.primary)
                        Text("Spotlight active on \(screen.localizedName)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText.opacity(0.85))
                    }
                case .behindNotchOrOverflow:
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(palette.secondary)
                        Text("Icon may be tucked behind the notch or a menu bar manager.")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText.opacity(0.85))
                            .lineLimit(2)
                    }
                case .hidden:
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.to.line.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(palette.secondary)
                        Text("Menu bar is auto-hidden in fullscreen—move cursor up to spot Iris.")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText.opacity(0.85))
                            .lineLimit(2)
                    }
                }

                Spacer()

                Button(action: {
                    HapticFeedbackService.shared.buttonTap()
                    settings.showMenuBarTimer.toggle()
                    MenuBarSpotlightController.shared.refreshSpotlight()
                    animVM.visibility = MenuBarManager.shared.statusItemVisibility()
                }) {
                    Text(settings.showMenuBarTimer ? OnboardingStrings.hideTimerButton : OnboardingStrings.showTimerButton)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(palette.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(palette.primary.opacity(0.14))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Toggle countdown digits beside menu bar icon")
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill((isDark ? palette.darkElevated : palette.lightElevated).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(primaryText.opacity(0.10), lineWidth: 0.9)
        )
    }

    private var finaleSparkleLayer: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                let angle = (Double(i) / 12.0) * Double.pi * 2.0
                let radius = 48.0 + animVM.sparkleBurst * 150.0
                Image(systemName: i % 3 == 0 ? "sparkle" : "star.fill")
                    .font(.system(size: i % 2 == 0 ? 11 : 7))
                    .foregroundColor(i % 2 == 0 ? palette.primary : palette.secondary)
                    .offset(
                        x: CGFloat(cos(angle) * radius),
                        y: CGFloat(sin(angle) * radius * 0.72) - 20
                    )
                    .opacity(Double(max(0.0, 1.0 - animVM.sparkleBurst)))
                    .scaleEffect(0.6 + animVM.sparkleBurst * 0.8)
            }
        }
    }
}

struct OnboardingFindAndFinaleStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingFindAndFinaleStepView(
            manager: OnboardingManager.shared,
            draft: OnboardingManager.shared.draft
        )
        .padding()
        .frame(width: 580, height: 420)
        .preferredColorScheme(.dark)
    }
}
