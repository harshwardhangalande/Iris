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
