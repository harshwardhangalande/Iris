import SwiftUI

final class BreakOverlayViewModel: ObservableObject {
    @Published var guidanceMessage: String = ""
    @Published var holdProgress: Double = 0.0
    @Published var isHolding: Bool = false
    @Published var splitOffset: CGFloat = 0.0
    private var holdTimer: Timer?

    deinit {
        holdTimer?.invalidate()
    }

    func startHoldTimer(onComplete: @escaping () -> Void) {
        isHolding = true
        holdProgress = 0.0
        holdTimer?.invalidate()
        let interval = 0.05
        let totalDuration = 3.0 // 3 seconds to skip in firm mode

        holdTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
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
        GeometryReader { geo in
            let fullSplitOffset = geo.size.height / 2 + 80

            ZStack {
                // Background according to Break Style
                if settings.breakStyle == "splitScreen" {
                    // Tactile physical texture canvas (Leather, Linen, Cutting Mat, Brushed Metal)
                    TacticalTextureCanvas(texture: settings.screenTexture, colorName: settings.textureColor)
                        .ignoresSafeArea()

                    // Split Desktop Curtain Reveal: slides completely offscreen to reveal full tactile texture
                    VStack(spacing: 0) {
                        // Top Curtain Panel
                        Rectangle()
                            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.96))
                            .frame(height: geo.size.height / 2)
                            .overlay(
                                VStack {
                                    Spacer()
                                    Rectangle().fill(Color.white.opacity(0.18)).frame(height: 1.5)
                                }
                            )
                            .offset(y: -vm.splitOffset)

                        // Bottom Curtain Panel
                        Rectangle()
                            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.96))
                            .frame(height: geo.size.height / 2)
                            .overlay(
                                VStack {
                                    Rectangle().fill(Color.white.opacity(0.18)).frame(height: 1.5)
                                    Spacer()
                                }
                            )
                            .offset(y: vm.splitOffset)
                    }
                    .ignoresSafeArea()
                    .onAppear {
                        vm.splitOffset = 0.0
                        withAnimation(.spring(response: 0.95, dampingFraction: 0.82)) {
                            vm.splitOffset = fullSplitOffset
                        }
                    }
                } else {
                    AmbientBackgroundView(theme: settings.ambientVisual)
                        .ignoresSafeArea()
                }

            LiquidGlassContainerView {
                VStack(spacing: 36) {
                    // Micro Notification Pill if active (with Liquid Glass)
                    if let microText = wellness.activeMicroNotification {
                        Text(microText)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .liquidGlassCapsule()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    Spacer()

                    // Main Central Break Card (Apple Liquid Glass)
                    VStack(spacing: 28) {
                        // Header Category & Subtitle
                        VStack(spacing: 8) {
                            Text(breakType == .shortBreak ? "20-20-20 RULE" : breakType.subtitle.uppercased())
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .tracking(3.0)
                                .foregroundColor(.white.opacity(0.65))

                            Text(breakType == .shortBreak ? "Look Away" : breakType.title)
                                .font(.system(size: 42, weight: .light, design: .serif))
                                .foregroundColor(.white)
                        }

                        // Circular Countdown Ring
                        ZStack {
                            Circle()
                                .stroke(Color.white.opacity(0.15), lineWidth: 8)
                                .frame(width: 170, height: 170)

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
                    .liquidGlassRounded(cornerRadius: 32)
                    .shadow(color: .black.opacity(0.35), radius: 30, y: 15)

                    Spacer()

                    // Action Controls (Skip / Snooze with Liquid Glass)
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
                                .liquidGlassCapsule()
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
                                    .foregroundColor(.white.opacity(0.75))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .liquidGlassCapsule()
                            }
                            .buttonStyle(.plain)

                        case .firm:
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
                            .liquidGlassCapsule()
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
                            VStack(spacing: 4) {
                                Text("Strict rest mode active")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.white.opacity(0.4))

                                Text("Emergency Exit: ⌘⇧Esc")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.25))
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(.bottom, 48)
                }
            }
        }
        .onAppear {
            vm.guidanceMessage = breakType.randomGuidanceMessage()
        }
    }
    }
}
