import SwiftUI
import AppKit

// MARK: - Canonical Support & Community Links
public enum IrisSupportLinks {
    public static let buyMeACoffeeURL = URL(string: "https://buymeacoffee.com/harshwardhangalande")!
    public static let websiteURL = URL(string: "https://harshwardhangalande.github.io/Iris/")!
    public static let githubURL = URL(string: "https://github.com/harshwardhangalande/Iris")!

    @MainActor
    public static func openBuyMeACoffee() {
        HapticFeedbackService.shared.buttonTap()
        AudioPlayerService.shared.playTactilePop()
        NSWorkspace.shared.open(buyMeACoffeeURL)
    }

    @MainActor
    public static func openWebsite() {
        HapticFeedbackService.shared.buttonTap()
        NSWorkspace.shared.open(websiteURL)
    }

    @MainActor
    public static func openGitHub() {
        HapticFeedbackService.shared.buttonTap()
        NSWorkspace.shared.open(githubURL)
    }
}

// MARK: - Animated Steaming Coffee Cup Graphic
public struct SteamingCoffeeCupView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cupSize: CGFloat
    let cupColor: Color
    let steamColor: Color
    let isHovered: Bool
    let isAnimating: Bool

    public init(
        cupSize: CGFloat = 18,
        cupColor: Color = Color(red: 1.0, green: 0.867, blue: 0.0),
        steamColor: Color = Color(red: 1.0, green: 0.88, blue: 0.35),
        isHovered: Bool = false,
        isAnimating: Bool = true
    ) {
        self.cupSize = cupSize
        self.cupColor = cupColor
        self.steamColor = steamColor
        self.isHovered = isHovered
        self.isAnimating = isAnimating
    }

    public var body: some View {
        ZStack(alignment: .top) {
            if !reduceMotion && isAnimating {
                TimelineView(.animation(minimumInterval: isHovered ? (1.0 / 24.0) : (1.0 / 15.0), paused: false)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    steamWisps(time: t)
                }
                .offset(y: -cupSize * 0.42)
            } else {
                steamWisps(time: 0.35)
                    .offset(y: -cupSize * 0.42)
            }

            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: cupSize, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [cupColor, PlayfulColor.secondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: cupColor.opacity(isHovered ? 0.55 : 0.25), radius: isHovered ? 7 : 3, y: 1)
                .scaleEffect(isHovered && !reduceMotion ? 1.08 : 1.0)
                .rotationEffect(.degrees(isHovered && !reduceMotion ? -4 : 0))
                .animation(.spring(response: 0.28, dampingFraction: 0.62), value: isHovered)
        }
    }

    @ViewBuilder
    private func steamWisps(time: TimeInterval) -> some View {
        let wispCount = 3
        HStack(spacing: cupSize * 0.14) {
            ForEach(0..<wispCount, id: \.self) { idx in
                let cycle = reduceMotion
                    ? 0.45
                    : (time * (isHovered ? 0.95 : 0.58) + Double(idx) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let yRise = -CGFloat(cycle) * (cupSize * 0.52)
                let xSway = sin(CGFloat(cycle) * .pi * 2.0 + CGFloat(idx)) * (cupSize * 0.08)
                let fade = reduceMotion ? 0.65 : sin(CGFloat(cycle) * .pi)

                Capsule(style: .continuous)
                    .fill(steamColor.opacity(Double(fade) * (isHovered ? 0.92 : 0.65)))
                    .frame(width: max(1.6, cupSize * 0.095), height: max(4.0, cupSize * 0.28))
                    .offset(x: xSway, y: yRise)
            }
        }
    }
}

// MARK: - Creative Buy Me a Coffee Surface Variants
public enum BuyMeACoffeeStyle {
    /// 28x28 continuous squircle for the Menu Bar Popover header
    case popoverTile
    /// Compact persistent card docked in the Settings sidebar footer
    case sidebarCompact
    /// Rich creator spotlight card for Settings -> About
    case heroCard
}

private final class CoffeeHoverState: ObservableObject {
    @Published var isHovered: Bool = false
    @Published var shimmerPhase: CGFloat = -1.2
}

public struct BuyMeACoffeeButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let style: BuyMeACoffeeStyle
    let isAnimating: Bool
    @StateObject private var state = CoffeeHoverState()

    // Canonical Buy Me a Coffee Palette tailored for Iris low-halation glass
    private let bmacYellow = Color(red: 1.0, green: 0.867, blue: 0.0)       // #FFDD00
    private let bmacWarmAmber = Color(red: 0.961, green: 0.651, blue: 0.259) // #F5A642
    private let bmacBevel = Color(red: 0.788, green: 0.541, blue: 0.0)       // #C98A00
    private let espressoInk = Color(red: 0.11, green: 0.08, blue: 0.03)

    public init(style: BuyMeACoffeeStyle, isAnimating: Bool = true) {
        self.style = style
        self.isAnimating = isAnimating
    }

    public var body: some View {
        Group {
            switch style {
            case .popoverTile:
                popoverTileBody
            case .sidebarCompact:
                sidebarCompactBody
            case .heroCard:
                heroCardBody
            }
        }
        .onChange(of: isAnimating) { active in
            if !active {
                state.isHovered = false
            }
        }
    }

    // MARK: 1. Menu Bar Popover Top-Left Symmetrical Tile
    private var popoverTileBody: some View {
        let isDark = colorScheme == .dark
        return Button(action: {
            IrisSupportLinks.openBuyMeACoffee()
        }) {
            ZStack {
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                bmacYellow.opacity(state.isHovered ? 0.24 : 0.14),
                                bmacWarmAmber.opacity(state.isHovered ? 0.18 : 0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                SteamingCoffeeCupView(
                    cupSize: 11.5,
                    cupColor: bmacYellow,
                    steamColor: isDark ? bmacYellow : bmacWarmAmber,
                    isHovered: state.isHovered,
                    isAnimating: isAnimating
                )
                .offset(y: 1.5)
            }
            .frame(width: 28, height: 28)
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .strokeBorder(
                        bmacYellow.opacity(state.isHovered ? 0.65 : (isDark ? 0.30 : 0.38)),
                        lineWidth: state.isHovered ? 0.9 : 0.6
                    )
            )
            .shadow(color: bmacYellow.opacity(state.isHovered ? 0.28 : 0.08), radius: state.isHovered ? 6 : 2)
            .scaleEffect(state.isHovered && !reduceMotion ? 1.06 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: state.isHovered)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            state.isHovered = hovering
        }
        .help("Fuel Iris updates — Buy Me a Coffee ☕")
    }

    // MARK: 2. Settings Sidebar Persistent Compact Pill
    private var sidebarCompactBody: some View {
        let isDark = colorScheme == .dark
        return Button(action: {
            IrisSupportLinks.openBuyMeACoffee()
        }) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [bmacYellow, bmacWarmAmber],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)

                    SteamingCoffeeCupView(
                        cupSize: 12,
                        cupColor: espressoInk,
                        steamColor: espressoInk.opacity(0.72),
                        isHovered: state.isHovered,
                        isAnimating: isAnimating
                    )
                    .offset(y: 1.5)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Buy Me a Coffee")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(PlayfulColor.primaryText(for: colorScheme))
                        .lineLimit(1)

                    Text("Keep Iris 100% free")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundColor(PlayfulColor.secondaryText(for: colorScheme))
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(bmacWarmAmber)
                    .offset(x: state.isHovered && !reduceMotion ? 1.5 : 0, y: state.isHovered && !reduceMotion ? -1.5 : 0)
                    .animation(.spring(response: 0.25, dampingFraction: 0.7), value: state.isHovered)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                bmacYellow.opacity(state.isHovered ? (isDark ? 0.16 : 0.20) : (isDark ? 0.09 : 0.12)),
                                bmacWarmAmber.opacity(state.isHovered ? 0.11 : 0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                    .strokeBorder(bmacYellow.opacity(state.isHovered ? 0.55 : 0.28), lineWidth: 0.9)
            )
            .scaleEffect(state.isHovered && !reduceMotion ? 1.02 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: state.isHovered)
            .contentShape(RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            state.isHovered = hovering
        }
        .help("Open buymeacoffee.com/harshwardhangalande")
    }

    // MARK: 3. Settings -> About Interactive Spotlight Card + 3D Pill CTA
    private var heroCardBody: some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                // Steaming Coffee Orb
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    bmacYellow.opacity(state.isHovered ? 0.34 : 0.22),
                                    bmacWarmAmber.opacity(0.08),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 4,
                                endRadius: 36
                            )
                        )
                        .frame(width: 66, height: 66)

                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isDark ? Color(red: 0.14, green: 0.12, blue: 0.08) : Color(red: 1.0, green: 0.96, blue: 0.84))
                        .frame(width: 54, height: 54)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(bmacYellow.opacity(state.isHovered ? 0.65 : 0.36), lineWidth: 1.2)
                        )

                    SteamingCoffeeCupView(
                        cupSize: 22,
                        cupColor: bmacYellow,
                        steamColor: bmacWarmAmber,
                        isHovered: state.isHovered,
                        isAnimating: isAnimating
                    )
                    .offset(y: 3)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Fuel Independent macOS Craft")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(PlayfulColor.primaryText(for: colorScheme))

                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(bmacYellow)
                            .scaleEffect(state.isHovered && !reduceMotion ? 1.2 : 1.0)
                    }

                    Text("Iris has zero subscriptions, zero telemetry, and stays free forever. If breaks keep your eyes fresh, consider buying a coffee.")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(PlayfulColor.secondaryText(for: colorScheme))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: {
                IrisSupportLinks.openBuyMeACoffee()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 13, weight: .black))
                    Text("Buy Me a Coffee")
                        .font(.system(size: 13.5, weight: .black, design: .rounded))
                    Image(systemName: "arrow.up.right.circle.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .opacity(0.85)
                }
                .frame(maxWidth: .infinity)
                .overlay(
                    GeometryReader { geo in
                        if !reduceMotion {
                            LinearGradient(
                                colors: [.clear, Color.white.opacity(0.45), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(width: 48)
                            .rotationEffect(.degrees(22))
                            .offset(x: state.shimmerPhase * geo.size.width)
                            .allowsHitTesting(false)
                        }
                    }
                    .clipShape(Capsule())
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .foregroundColor(espressoInk)
            .background(Capsule().fill(bmacYellow))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75))
        }
        .padding(16)
        .frame(maxWidth: 460)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: PlayfulRadius.large, style: .continuous)
                    .fill(PlayfulColor.elevatedBackground(for: colorScheme))

                RoundedRectangle(cornerRadius: PlayfulRadius.large, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                bmacYellow.opacity(isDark ? 0.11 : 0.15),
                                PlayfulColor.primary.opacity(isDark ? 0.06 : 0.05),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: PlayfulRadius.large, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            bmacYellow.opacity(state.isHovered ? 0.65 : 0.35),
                            PlayfulColor.primary.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        )
        .shadow(color: bmacYellow.opacity(state.isHovered ? 0.18 : 0.08), radius: state.isHovered ? 16 : 8, y: 6)
        .onHover { hovering in
            state.isHovered = hovering
            if hovering && !reduceMotion {
                state.shimmerPhase = -0.35
                withAnimation(.easeInOut(duration: 0.75)) {
                    state.shimmerPhase = 1.35
                }
            }
        }
    }
}
