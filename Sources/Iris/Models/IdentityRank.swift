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

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var panelAppearance: IrisDesign.Appearance?

    init(lifetimeActions: Int, appearance: IrisDesign.Appearance, onClose: @escaping () -> Void) {
        self.init(lifetimeActions: lifetimeActions, isDark: appearance.dark, onClose: onClose)
        panelAppearance = appearance
    }

    private typealias Space = IrisDesign.Space
    private typealias Typography = IrisDesign.Typography
    private typealias Layout = IrisDesign.Stats

    private var appearance: IrisDesign.Appearance {
        panelAppearance ?? .init(dark: isDark ?? (envColorScheme == .dark), theme: .biophilicSage,
                                 increasedContrast: contrast == .increased,
                                 reduceTransparency: reduceTransparency, reduceMotion: reduceMotion)
    }

    public var body: some View {
        let current = IrisIdentityRank.forLifetimeActions(lifetimeActions)
        VStack(alignment: .leading, spacing: Space.small) {
            HStack(spacing: Space.small) {
                Text("Identity ranks").font(Typography.heading).accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.zero)
                Text("\(lifetimeActions) total").font(Typography.action).monospacedDigit()
                    .foregroundStyle(appearance.secondary)
                if compact {
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(IrisDesign.Icon.inline)
                            .frame(width: Layout.dateTarget, height: Layout.dateTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PanelNavigationStyle(appearance: appearance))
                    .accessibilityLabel("Close identity ranks")
                }
            }
            progress(current).frame(height: Space.large)
            VStack(spacing: Space.tight) {
                ForEach(IrisIdentityRank.allCases, id: \.self) { rank in
                    row(rank, current: rank == current)
                }
            }
            if compact {
                Button(action: onClose) {
                    Text("Back").font(Typography.action)
                        .frame(maxWidth: .infinity).frame(height: Space.roomy)
                        .contentShape(IrisDesign.Radius.capsule)
                }
                .buttonStyle(PanelActionStyle(appearance: appearance, primary: false))
            }
        }
        .foregroundStyle(appearance.primary)
        .padding(compact ? Space.zero : Space.regular)
    }

    @ViewBuilder private func progress(_ current: IrisIdentityRank) -> some View {
        if let next = current.nextRank {
            let remaining = max(0, next.minimumActions - lifetimeActions)
            let span = max(1, next.minimumActions - current.minimumActions)
            let pct = min(1.0, max(0.0, CGFloat(lifetimeActions - current.minimumActions) / CGFloat(span)))
            VStack(spacing: Space.tight) {
                HStack(spacing: Space.small) {
                    Text("\(remaining) more rests or habits to \(next.rawValue)")
                        .foregroundStyle(appearance.secondary)
                    Spacer(minLength: Space.zero)
                    Text("\(lifetimeActions)/\(next.minimumActions)").monospacedDigit()
                }
                .font(Typography.caption)
                .lineLimit(1).minimumScaleFactor(Layout.minimumScale)
                GeometryReader { frame in
                    IrisDesign.Radius.capsule.fill(appearance.track)
                        .overlay(alignment: .leading) {
                            IrisDesign.Radius.capsule.fill(appearance.accent)
                                .frame(width: max(Space.tight, frame.size.width * pct))
                        }
                }
                .frame(height: IrisDesign.Now.track)
                .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
        } else {
            Text("Top rank reached through breaks and habits.")
                .font(Typography.caption).foregroundStyle(appearance.secondary)
        }
    }

    private func row(_ rank: IrisIdentityRank, current: Bool) -> some View {
        let unlocked = lifetimeActions >= rank.minimumActions
        let tint = unlocked ? appearance.accent : appearance.secondary
        return HStack(spacing: Space.small) {
            Image(systemName: rank.badgeIcon).font(IrisDesign.Icon.inline)
                .foregroundStyle(tint).frame(width: Space.regular).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.tight) {
                HStack(spacing: Space.small) {
                    Text(rank.rawValue).font(current ? Typography.action : Typography.body)
                    if current {
                        Text("Current").font(Typography.caption)
                    }
                }
                if !compact {
                    Text(rank.tierDescription).font(Typography.caption).foregroundStyle(appearance.secondary)
                }
            }
            Spacer(minLength: Space.zero)
            Text(rank.rangeLabel).font(Typography.caption).monospacedDigit()
            Image(systemName: unlocked ? "checkmark.circle" : "lock")
                .font(IrisDesign.Icon.inline).frame(width: Space.regular).foregroundStyle(tint)
                .accessibilityLabel(unlocked ? "Unlocked" : "Locked")
        }
        .padding(.horizontal, Space.small)
        .frame(minHeight: compact ? Layout.rankRow : Space.generous)
        .background(current ? appearance.highlight : IrisDesign.clear,
                    in: RoundedRectangle(cornerRadius: IrisDesign.Radius.small, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
