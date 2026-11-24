import SwiftUI
import AppKit

public final class CelebrationViewModel: ObservableObject {
    @Published public var scale: CGFloat = 0.6
    @Published public var opacity: Double = 0.0
    @Published public var particleProgress: CGFloat = 0.0
    @Published public var isDismissing: Bool = false
    
    private var autoDismissWorkItem: DispatchWorkItem?

    deinit {
        autoDismissWorkItem?.cancel()
    }

    public func startPresentation(reduceMotion: Bool, onDismiss: @escaping () -> Void) {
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
            self?.dismiss(reduceMotion: reduceMotion, onDismiss: onDismiss)
        }
        autoDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: work)
    }

    public func dismiss(reduceMotion: Bool, onDismiss: @escaping () -> Void) {
        guard !isDismissing else { return }
        isDismissing = true
        autoDismissWorkItem?.cancel()

        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
            scale = reduceMotion ? 1.0 : 0.8
            opacity = 0.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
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

    public var body: some View {
        ZStack {
            // Click-through / Dismiss on outside tap
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture {
                    vm.dismiss(reduceMotion: reduceMotion, onDismiss: onDismiss)
                }

            // Confetti Burst Particles (runs only on primary display)
            if !reduceMotion {
                confettiParticles
            }

            // Central Playful Celebration Card
            VStack(spacing: 16) {
                // Joyful Mascot
                IrisMascotView(size: 72, mood: .celebrating)
                    .padding(.top, 4)

                VStack(spacing: 6) {
                    Text("Break Completed!")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(Color.white)

                    Text("Your eyes are rested and refreshed.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.85))
                }

                // Streak or Milestone Pill
                HStack(spacing: 8) {
                    if streakDays > 1 {
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(PlayfulColor.sunflower)
                            Text("\(streakDays)-Day Streak!")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                        }
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(PlayfulColor.mintGreen)
                            Text("\(breakCountToday) / \(settings.dailyBreakGoal) Daily Goal")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(PlayfulColor.slateBase.opacity(0.9))
                        .overlay(
                            Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                )

                // 3D Pressable Dismiss Button
                Button(action: {
                    vm.dismiss(reduceMotion: reduceMotion, onDismiss: onDismiss)
                }) {
                    Text("KEEP GOING")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .tracking(1.0)
                }
                .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.medium, depth: 3.5, horizontalPadding: 28, verticalPadding: 10)
                .padding(.top, 4)
            }
            .frame(width: 320)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .playfulCard(cornerRadius: 32, bevelDepth: 6)
            .shadow(color: Color.black.opacity(0.4), radius: 32, y: 16)
            .scaleEffect(vm.scale)
            .opacity(vm.opacity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Break completed! \(streakDays > 1 ? "\(streakDays) day streak" : "\(breakCountToday) breaks completed today"). Keep going button.")
        }
        .onAppear {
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
