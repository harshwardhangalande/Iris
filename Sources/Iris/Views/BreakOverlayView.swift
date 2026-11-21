import SwiftUI

final class BreakOverlayViewModel: ObservableObject {
    @Published var guidanceMessage: String = ""
    @Published var holdProgress: Double = 0.0
    @Published var isHolding: Bool = false
    private var holdTimer: Timer?

    func startHoldTimer(onComplete: @escaping () -> Void) {
        isHolding = true
        holdProgress = 0.0
        holdTimer?.invalidate()
        let interval = 0.05
        let totalDuration = 3.0 // 3 seconds to skip in firm mode

        holdTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            guard let self = self else { return }
            self.holdProgress += interval / totalDuration
            if self.holdProgress >= 1.0 {
                timer.invalidate()
                self.isHolding = false
                onComplete()
            }
        }
    }

    func cancelHoldTimer() {
        isHolding = false
        holdProgress = 0.0
        holdTimer?.invalidate()
        holdTimer = nil
    }
}

public struct BreakOverlayView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var wellness = WellnessManager.shared
    @StateObject private var vm = BreakOverlayViewModel()

    let breakType: BreakType

    public init(breakType: BreakType) {
        self.breakType = breakType
    }

    private var progress: Double {
        guard timerManager.currentBreakDuration > 0 else { return 0 }
        return 1.0 - (timerManager.timeRemaining / timerManager.currentBreakDuration)
    }

    private var formattedTime: String {
        let seconds = Int(timerManager.timeRemaining)
        if seconds >= 60 {
            return String(format: "%d:%02d", seconds / 60, seconds % 60)
        } else {
            return "\(seconds)s"
        }
    }

    public var body: some View {
        ZStack {
            AmbientBackgroundView(theme: settings.ambientVisual)
                .ignoresSafeArea()

            VStack(spacing: 36) {
                // Micro Notification Pill if active
                if let microText = wellness.activeMicroNotification {
                    Text(microText)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.18))
                                .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                // Main Central Break Card
                VStack(spacing: 28) {
                    // Header Category & Subtitle
                    VStack(spacing: 8) {
                        Text(breakType.subtitle.uppercased())
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .tracking(2.5)
                            .foregroundColor(.white.opacity(0.65))

                        Text(breakType.title)
                            .font(.system(size: 40, weight: .light, design: .serif))
                            .foregroundColor(.white)
                    }

                    // Circular Countdown Ring
                    ZStack {
                        // Background circle ring
                        Circle()
                            .stroke(Color.white.opacity(0.15), lineWidth: 8)
                            .frame(width: 170, height: 170)

                        // Animated progress ring
                        Circle()
                            .trim(from: 0.0, to: CGFloat(progress))
                            .stroke(
                                LinearGradient(
                                    colors: [Color.cyan, Color.teal, Color.mint],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .frame(width: 170, height: 170)
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1.0), value: progress)

                        // Central Time Display
                        VStack(spacing: 4) {
                            Text(formattedTime)
                                .font(.system(size: 42, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)

                            Text("remaining")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    // Rotating Guidance Message
                    Text(vm.guidanceMessage)
                        .font(.system(size: 17, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                        .lineSpacing(4)
                        .padding(.horizontal, 24)
                }
                .padding(.vertical, 40)
                .padding(.horizontal, 48)
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(.ultraThinMaterial.opacity(0.8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 32)
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.4), radius: 30, y: 15)
                )

                Spacer()

                // Action Controls (Skip / Snooze)
                HStack(spacing: 20) {
                    // Snooze Button
                    if stats.remainingSnoozesToday > 0 && settings.discipline != .strict {
                        Button(action: {
                            timerManager.snoozeBreak(seconds: 300)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "clock.arrow.circlepath")
                                Text("Snooze 5m (\(stats.remainingSnoozesToday) left)")
                            }
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.12))
                                    .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Skip Button based on Discipline
                    switch settings.discipline {
                    case .gentle:
                        Button(action: {
                            timerManager.skipBreak()
                        }) {
                            Text("Skip Break")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.65))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)

                    case .firm:
                        // Hold to skip
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.08))
                                .frame(width: 140, height: 36)

                            Capsule()
                                .fill(Color.white.opacity(0.28))
                                .frame(width: 140 * CGFloat(vm.holdProgress), height: 36)

                            Text(vm.isHolding ? "Keep holding..." : "Hold to Skip")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.85))
                                .frame(width: 140, height: 36)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { _ in
                                    if !vm.isHolding {
                                        vm.startHoldTimer {
                                            timerManager.skipBreak()
                                        }
                                    }
                                }
                                .onEnded { _ in
                                    vm.cancelHoldTimer()
                                }
                        )

                    case .strict:
                        Text("Strict rest mode active")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.4))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                }
                .padding(.bottom, 48)
            }
        }
        .onAppear {
            vm.guidanceMessage = breakType.randomGuidanceMessage()
        }
    }
}
