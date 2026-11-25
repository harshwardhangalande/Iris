import SwiftUI

// MARK: - Reflective Identity Ranks (Don Norman Reflective Level)
public enum IrisIdentityRank: String, CaseIterable {
    case mindfulStarter = "Mindful Starter"
    case focusApprentice = "Focus Apprentice"
    case rhythmKeeper = "Rhythm Keeper"
    case visionGuardian = "Vision Guardian"
    case masterOfFlow = "Master of Flow"

    public var badgeIcon: String {
        switch self {
        case .mindfulStarter: return "leaf.fill"
        case .focusApprentice: return "sparkles"
        case .rhythmKeeper: return "waveform.path.ecg"
        case .visionGuardian: return "eye.circle.fill"
        case .masterOfFlow: return "crown.fill"
        }
    }

    public var minimumActions: Int {
        switch self {
        case .mindfulStarter: return 0
        case .focusApprentice: return 5
        case .rhythmKeeper: return 20
        case .visionGuardian: return 50
        case .masterOfFlow: return 100
        }
    }

    public var rangeLabel: String {
        switch self {
        case .mindfulStarter: return "0–4"
        case .focusApprentice: return "5–19"
        case .rhythmKeeper: return "20–49"
        case .visionGuardian: return "50–99"
        case .masterOfFlow: return "100+"
        }
    }

    public var tierDescription: String {
        switch self {
        case .mindfulStarter: return "First rests & habits"
        case .focusApprentice: return "Building consistency"
        case .rhythmKeeper: return "Steady 20-20-20 cadence"
        case .visionGuardian: return "Strong eye protection"
        case .masterOfFlow: return "Peak rest mastery"
        }
    }

    public var nextRank: IrisIdentityRank? {
        let cases = Self.allCases
        guard let idx = cases.firstIndex(of: self), idx + 1 < cases.count else { return nil }
        return cases[idx + 1]
    }

    public static func forLifetimeActions(_ count: Int) -> IrisIdentityRank {
        switch count {
        case 100...: return .masterOfFlow
        case 50..<100: return .visionGuardian
        case 20..<50: return .rhythmKeeper
        case 5..<20: return .focusApprentice
        default: return .mindfulStarter
        }
    }
}

// MARK: - Full Identity Rank Chart View (Menu Bar Popover & Settings)
public struct IdentityRankChartView: View {
    @Environment(\.colorScheme) private var envColorScheme
    let lifetimeActions: Int
    let isDark: Bool?
    let compact: Bool
    let onClose: () -> Void

    public init(
        lifetimeActions: Int,
        isDark: Bool? = nil,
        compact: Bool = true,
        onClose: @escaping () -> Void
    ) {
        self.lifetimeActions = max(0, lifetimeActions)
        self.isDark = isDark
        self.compact = compact
        self.onClose = onClose
    }

    private var resolvedDark: Bool {
        isDark ?? (envColorScheme == .dark)
    }

    private var primaryText: Color {
        resolvedDark ? .white : .black
    }

    private var secondaryText: Color {
        resolvedDark ? Color.white.opacity(0.68) : Color.black.opacity(0.62)
    }

    public var body: some View {
        let currentRank = IrisIdentityRank.forLifetimeActions(lifetimeActions)

        VStack(alignment: .leading, spacing: compact ? 5 : 10) {
            HStack(spacing: 6) {
                Image(systemName: currentRank.badgeIcon)
                    .font(.system(size: compact ? 12 : 14, weight: .bold))
                    .foregroundColor(PlayfulColor.primary)
                Text("Identity Ranks")
                    .font(.system(size: compact ? 12 : 14, weight: .bold, design: .rounded))
                    .foregroundColor(primaryText)

                Spacer()

                Text("\(lifetimeActions) total")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(PlayfulColor.primary)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                            .fill(PlayfulColor.primary.opacity(0.14))
                    )

                if compact {
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(secondaryText)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let nextRank = currentRank.nextRank {
                let remaining = max(0, nextRank.minimumActions - lifetimeActions)
                let span = max(1, nextRank.minimumActions - currentRank.minimumActions)
                let pct = min(1.0, max(0.0, CGFloat(lifetimeActions - currentRank.minimumActions) / CGFloat(span)))

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack {
                        Text("\(remaining) more rests or habits to reach \(nextRank.rawValue)")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundColor(secondaryText)
                        Spacer()
                        Text("\(lifetimeActions)/\(nextRank.minimumActions)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(primaryText.opacity(0.85))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(resolvedDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                                .frame(height: 3.5)
                            Capsule()
                                .fill(PlayfulColor.primary)
                                .frame(width: max(4, geo.size.width * pct), height: 3.5)
                        }
                    }
                    .frame(height: 3.5)
                }
            } else {
                Text("Top rank unlocked · based on total completed breaks & wellness habits.")
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundColor(PlayfulColor.secondary)
                    .lineLimit(1)
            }

            VStack(spacing: compact ? 3 : 5) {
                ForEach(IrisIdentityRank.allCases, id: \.self) { rank in
                    let isCurrent = (rank == currentRank)
                    let isUnlocked = lifetimeActions >= rank.minimumActions

                    HStack(spacing: 7) {
                        Image(systemName: rank.badgeIcon)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(isUnlocked ? PlayfulColor.primary : secondaryText.opacity(0.5))
                            .frame(width: 14)

                        VStack(alignment: .leading, spacing: 0.5) {
                            HStack(spacing: 5) {
                                Text(rank.rawValue)
                                    .font(.system(size: compact ? 10.5 : 11.5, weight: isCurrent ? .heavy : .semibold, design: .rounded))
                                    .foregroundColor(isUnlocked ? primaryText : secondaryText)

                                if isCurrent {
                                    Text("CURRENT")
                                        .font(.system(size: 7.5, weight: .black, design: .rounded))
                                        .foregroundColor(PlayfulColor.primary)
                                        .padding(.horizontal, 4.5)
                                        .padding(.vertical, 1)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(PlayfulColor.primary.opacity(0.18))
                                        )
                                }
                            }
                            if !compact {
                                Text(rank.tierDescription)
                                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                    .foregroundColor(secondaryText)
                            }
                        }

                        Spacer()

                        Text(rank.rangeLabel)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(isUnlocked ? primaryText.opacity(0.88) : secondaryText.opacity(0.7))

                        Image(systemName: isUnlocked ? "checkmark.circle.fill" : "lock.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(isUnlocked ? PlayfulColor.primary : secondaryText.opacity(0.38))
                            .frame(width: 12)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, compact ? 3.5 : 6)
                    .background(
                        RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                            .fill(
                                isCurrent
                                    ? PlayfulColor.primary.opacity(resolvedDark ? 0.14 : 0.11)
                                    : (resolvedDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                            .strokeBorder(
                                isCurrent ? PlayfulColor.primary.opacity(0.38) : Color.clear,
                                lineWidth: 0.8
                            )
                    )
                }
            }

            if compact {
                Button(action: onClose) {
                    Text("Back")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(PlayfulColor.primary))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(compact ? 10 : 14)
        .background(
            RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous)
                .fill(resolvedDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous)
                .strokeBorder(resolvedDark ? Color.white.opacity(0.11) : Color.black.opacity(0.09), lineWidth: 0.5)
        )
    }
}

// MARK: - White-Hat Companion Sanctuary Props (Never Decay or Die)
public enum SanctuaryProp: String, CaseIterable, Identifiable {
    case ceramicTeacup = "ceramicTeacup"
    case deskFern = "deskFern"
    case hearthLantern = "hearthLantern"
    case prismCharm = "prismCharm"
    case zenCushion = "zenCushion"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ceramicTeacup: return "Matcha Mug"
        case .deskFern: return "Sage Fern"
        case .hearthLantern: return "Amber Lamp"
        case .prismCharm: return "Horizon Star"
        case .zenCushion: return "Zen Cushion"
        }
    }

    public var unlockThreshold: Int {
        switch self {
        case .ceramicTeacup: return 1
        case .deskFern: return 5
        case .hearthLantern: return 15
        case .prismCharm: return 35
        case .zenCushion: return 75
        }
    }

    public var symbolName: String {
        switch self {
        case .ceramicTeacup: return "cup.and.saucer.fill"
        case .deskFern: return "leaf.fill"
        case .hearthLantern: return "lamp.desk.fill"
        case .prismCharm: return "star.leadinghalf.filled"
        case .zenCushion: return "moon.stars.fill"
        }
    }

    public var tintColor: Color {
        switch self {
        case .ceramicTeacup: return PlayfulColor.skyBlue
        case .deskFern: return PlayfulColor.primary
        case .hearthLantern: return PlayfulColor.secondary
        case .prismCharm: return PlayfulColor.grape
        case .zenCushion: return PlayfulColor.softAlert
        }
    }

    public func isUnlocked(lifetimeActions: Int) -> Bool {
        lifetimeActions >= unlockThreshold
    }
}

// MARK: - Sanctuary Habitat Stage Around Companion (Settings & Reflections)
public struct CompanionSanctuaryHabitatView: View {
    @ObservedObject var settings = AppSettings.shared
    let lifetimeActions: Int
    let mood: MascotMood
    let actionKind: String?
    let mascotSize: CGFloat
    let onPetTap: () -> Void

    public init(
        lifetimeActions: Int,
        mood: MascotMood,
        actionKind: String?,
        mascotSize: CGFloat = 64,
        onPetTap: @escaping () -> Void
    ) {
        self.lifetimeActions = lifetimeActions
        self.mood = mood
        self.actionKind = actionKind
        self.mascotSize = mascotSize
        self.onPetTap = onPetTap
    }

    public var body: some View {
        ZStack {
            // Subtle warm biophilic habitat aura behind mascot
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            PlayfulColor.primary.opacity(0.18),
                            PlayfulColor.secondary.opacity(0.08),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: mascotSize * 0.85
                    )
                )
                .frame(width: mascotSize * 1.45, height: mascotSize * 1.45)

            // Unlocked White-Hat Props Orbiting Gently Around Companion Desk
            if SanctuaryProp.zenCushion.isUnlocked(lifetimeActions: lifetimeActions) {
                Capsule()
                    .fill(PlayfulColor.primary.opacity(0.28))
                    .overlay(Capsule().stroke(PlayfulColor.primary.opacity(0.45), lineWidth: 1))
                    .frame(width: mascotSize * 0.92, height: mascotSize * 0.22)
                    .offset(y: mascotSize * 0.44)
            }

            if SanctuaryProp.deskFern.isUnlocked(lifetimeActions: lifetimeActions) {
                propBadge(prop: .deskFern)
                    .offset(x: -mascotSize * 0.56, y: mascotSize * 0.30)
            }

            if SanctuaryProp.ceramicTeacup.isUnlocked(lifetimeActions: lifetimeActions) {
                propBadge(prop: .ceramicTeacup)
                    .offset(x: mascotSize * 0.56, y: mascotSize * 0.32)
            }

            if SanctuaryProp.hearthLantern.isUnlocked(lifetimeActions: lifetimeActions) {
                propBadge(prop: .hearthLantern)
                    .offset(x: -mascotSize * 0.52, y: -mascotSize * 0.38)
            }

            if SanctuaryProp.prismCharm.isUnlocked(lifetimeActions: lifetimeActions) {
                propBadge(prop: .prismCharm)
                    .offset(x: mascotSize * 0.52, y: -mascotSize * 0.38)
            }

            Button(action: onPetTap) {
                IrisMascotView(
                    size: mascotSize,
                    mood: mood,
                    character: settings.activeMascot,
                    actionKind: actionKind
                )
            }
            .buttonStyle(.plain)
            .help("Click to give \(settings.activeMascot.name) a friendly tap!")
        }
        .frame(width: mascotSize * 1.55, height: mascotSize * 1.38)
    }

    private func propBadge(prop: SanctuaryProp) -> some View {
        ZStack {
            Circle()
                .fill(prop.tintColor.opacity(0.18))
                .frame(width: 22, height: 22)
                .overlay(Circle().stroke(prop.tintColor.opacity(0.45), lineWidth: 0.8))

            Image(systemName: prop.symbolName)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(prop.tintColor)
        }
        .help("\(prop.title) (Unlocked)")
    }
}
