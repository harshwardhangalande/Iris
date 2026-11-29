import SwiftUI
import AppKit

public final class CelebrationViewModel: ObservableObject {
    @Published public var scale: CGFloat = 0.6
    @Published public var opacity: Double = 0.0
    @Published public var particleProgress: CGFloat = 0.0
    @Published public var isDismissing: Bool = false
    @Published public var resolvedHeadline: String = ""
    
    private var autoDismissWorkItem: DispatchWorkItem?
    private var presentationGeneration: Int = 0

    deinit {
        autoDismissWorkItem?.cancel()
    }

    public func startPresentation(reduceMotion: Bool, onDismiss: @escaping () -> Void) {
        presentationGeneration += 1
        let gen = presentationGeneration
        scale = reduceMotion ? 1.0 : 0.6
        opacity = 0.0
        particleProgress = 0.0
        isDismissing = false

        withAnimation(.spring(response: 0.38, dampingFraction: 0.62)) {
            scale = 1.0
            opacity = 1.0
        }

        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.95)) {
                particleProgress = 1.0
            }
        }

        autoDismissWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.presentationGeneration == gen else { return }
            self.dismiss(reduceMotion: reduceMotion, onDismiss: onDismiss)
        }
        autoDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: work)
    }

    public func dismiss(reduceMotion: Bool, onDismiss: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        autoDismissWorkItem?.cancel()
        let gen = presentationGeneration

        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
            scale = reduceMotion ? 1.0 : 0.8
            opacity = 0.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard self?.presentationGeneration == gen else { return }
            onDismiss()
        }
    }
}

public struct CelebrationOverlayView: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = CelebrationViewModel()

    let onDismiss: () -> Void

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    private var streakDays: Int {
        stats.currentStreakDays
    }

    private var breakCountToday: Int {
        stats.todayStats.breaksCompleted
    }

    private var finaleHeadline: String {
        vm.resolvedHeadline.isEmpty ? "Eyes Rested & Refreshed" : vm.resolvedHeadline
    }

    private var finaleImpact: String {
        ContextualCopyEngine.shared.breakFinaleImpactLine(
            workSecondsToday: stats.todayStats.workTimeSeconds,
            breaksToday: max(1, breakCountToday)
        )
    }

    public var body: some View {
        ZStack {
            // Pass clicks through everywhere outside the card itself (no modal full-screen blocker)
            Color.clear

            // Confetti Burst Particles (runs only on primary display)
            if !reduceMotion {
                confettiParticles
                    .allowsHitTesting(false)
            }

            // Peak-End Restorative Finale Card
            VStack(spacing: 14) {
                // Reflective Identity Rank Tag (Don Norman Reflective Tier)
                let rank = stats.currentIdentityRank
                HStack(spacing: 5) {
                    Image(systemName: rank.badgeIcon)
                        .font(.system(size: 10, weight: .bold))
                    Text(rank.rawValue.uppercased())
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .tracking(1.1)
                }
                .foregroundColor(PlayfulColor.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 3.5)
                .background(
                    RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                        .fill(PlayfulColor.primary.opacity(0.15))
                )

                if settings.companionEnabled {
                    // Joyful Companion with Cozy Sanctuary Aura
                    IrisMascotView(size: 70, mood: .celebrating)
                        .padding(.top, 2)
                } else {
                    ZStack {
                        Circle()
                            .fill(PlayfulColor.primary.opacity(0.16))
                            .frame(width: 52, height: 52)
                        Image(systemName: "sparkles")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(PlayfulColor.primary)
                    }
                    .padding(.top, 2)
                }

                VStack(spacing: 5) {
                    Text(finaleHeadline)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(PlayfulColor.primaryText(for: .dark))
                        .multilineTextAlignment(.center)

                    Text(finaleImpact)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(PlayfulColor.primaryText(for: .dark).opacity(0.82))
                        .multilineTextAlignment(.center)
                }

                // Streak & Earned Rest Shield Badge (Unified Squircle)
                HStack(spacing: 10) {
                    if streakDays > 1 {
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(PlayfulColor.secondary)
                            Text("\(streakDays)-Day Streak")
                                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                                .foregroundColor(PlayfulColor.primaryText(for: .dark))
                        }
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "target")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(PlayfulColor.primary)
                            Text("\(breakCountToday) / \(settings.dailyBreakGoal) Daily Goal")
                                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                                .foregroundColor(PlayfulColor.primaryText(for: .dark))
                        }
                    }

                    if stats.restShieldsCount > 0 {
                        Divider()
                            .frame(height: 12)
                            .opacity(0.35)

                        HStack(spacing: 4) {
                            Image(systemName: "shield.lefthalf.filled")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(PlayfulColor.primary)
                            Text("\(stats.restShieldsCount)")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundColor(PlayfulColor.primaryText(for: .dark))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .fill(PlayfulColor.slateBase.opacity(0.92))
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                )

                // Hero Capsule CTA Button
                Button(action: {
                    vm.dismiss(reduceMotion: reduceMotion, onDismiss: onDismiss)
                }) {
                    Text("KEEP GOING")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .tracking(1.0)
                }
                .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.5, horizontalPadding: 28, verticalPadding: 10)
                .padding(.top, 2)
            }
            .frame(width: 344)
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
            .playfulCard(cornerRadius: PlayfulRadius.card, bevelDepth: 6)
            .shadow(color: Color.black.opacity(0.4), radius: 32, y: 16)
            .scaleEffect(vm.scale)
            .opacity(vm.opacity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(finaleHeadline). \(finaleImpact). Keep going button.")
        }
        .onAppear {
            vm.resolvedHeadline = ContextualCopyEngine.shared.breakFinaleHeadline(
                breaksToday: breakCountToday,
                streakDays: streakDays,
                shieldsCount: stats.restShieldsCount,
                character: settings.activeMascot
            )
            vm.startPresentation(reduceMotion: reduceMotion, onDismiss: onDismiss)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Lightweight Native Particle Burst (Zero CPU after completion)
    private var confettiParticles: some View {
        let colors = [
            PlayfulColor.sunflower,
            PlayfulColor.mintGreen,
            PlayfulColor.coral,
            PlayfulColor.skyBlue,
            PlayfulColor.grape
        ]

        return ZStack {
            ForEach(0..<20, id: \.self) { i in
                let angle = Double(i) * (360.0 / 20.0)
                let radians = angle * .pi / 180.0
                let distance: CGFloat = 160 + CGFloat((i % 5) * 22)
                let targetX = cos(radians) * distance * vm.particleProgress
                let targetY = sin(radians) * distance * vm.particleProgress
                let particleColor = colors[i % colors.count]
                let isCircle = (i % 2 == 0)

                Group {
                    if isCircle {
                        Circle()
                            .fill(particleColor)
                            .frame(width: 8, height: 8)
                    } else {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(particleColor)
                            .frame(width: 9, height: 6)
                            .rotationEffect(.degrees(angle * 2.5 * Double(vm.particleProgress)))
                    }
                }
                .offset(x: targetX, y: targetY)
                .opacity(Double(1.0 - vm.particleProgress * 0.9))
                .scaleEffect(1.0 + vm.particleProgress * 0.3)
            }
        }
    }
}
