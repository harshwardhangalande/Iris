import SwiftUI

final class BreakOverlayViewModel: ObservableObject {
    @Published var guidanceMessage: String = ""
    @Published var splitOffset: CGFloat = 0.0
    @Published var pauseRemaining: Int = 3
    private var pauseTimer: Timer?

    deinit {
        pauseTimer?.invalidate()
    }

    func startPauseCountdown() {
        pauseRemaining = 3
        pauseTimer?.invalidate()
        pauseTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            if self.pauseRemaining > 0 {
                self.pauseRemaining -= 1
            } else {
                timer.invalidate()
                self.pauseTimer = nil
            }
        }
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
            ZStack {
                // Background according to Break Style
                if settings.breakStyle == "splitScreen" {
                    // 1. Dark charcoal backdrop across the whole screen (Matches Iris Screenshot)
                    Color(red: 0.16, green: 0.16, blue: 0.17)
                        .ignoresSafeArea()

                    // 2. Horizontal Tactile Banner Splitting the Screen Horizontally
                    let bannerHeight = min(420, max(360, geo.size.height * 0.44))
                    VStack {
                        Spacer()
                        ZStack {
                            // Tactile physical texture canvas (Leather, Linen, Cutting Mat, Brushed Metal)
                            TacticalTextureCanvas(texture: settings.screenTexture, colorName: settings.textureColor)

                            // Top stitched dashed line with indented groove
                            VStack {
                                HStack {
                                    Rectangle()
                                        .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 6]))
                                        .frame(height: 2)
                                }
                                .padding(.top, 14)
                                Spacer()
                                // Bottom stitched dashed line with indented groove
                                HStack {
                                    Rectangle()
                                        .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 6]))
                                        .frame(height: 2)
                                }
                                .padding(.bottom, 14)
                            }
                        }
                        .frame(width: geo.size.width, height: bannerHeight)
                        .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
                        .shadow(color: Color.black.opacity(0.40), radius: 24, y: -12)
                        Spacer()
                    }
                    .ignoresSafeArea()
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
                                BreakOverlayController.shared.dismissOverlay()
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
                            .satisfyingPopOnHover()
                        }

                        // Skip Button based on Discipline
                        switch settings.discipline {
                        case .gentle:
                            Button(action: {
                                timerManager.skipBreak()
                                BreakOverlayController.shared.dismissOverlay()
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "forward.fill")
                                        .font(.system(size: 11))
                                    Text("Skip Break")
                                }
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.85))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .liquidGlassCapsule()
                            }
                            .buttonStyle(.plain)
                            .satisfyingPopOnHover()

                        case .firm:
                            Button(action: {
                                timerManager.skipBreak()
                                BreakOverlayController.shared.dismissOverlay()
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "circle")
                                        .font(.system(size: 11, weight: .bold))
                                    if vm.pauseRemaining > 0 {
                                        Text("Skip Break (\(vm.pauseRemaining)s)")
                                    } else {
                                        Text("Skip Break")
                                    }
                                }
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.85))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .liquidGlassCapsule()
                            }
                            .buttonStyle(.plain)
                            .satisfyingPopOnHover()

                        case .strict:
                            Button(action: {
                                timerManager.skipBreak()
                                BreakOverlayController.shared.dismissOverlay()
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "circle.slash")
                                        .font(.system(size: 11))
                                    Text("Emergency Skip (⌘⇧Esc)")
                                }
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .liquidGlassCapsule()
                            }
                            .buttonStyle(.plain)
                            .satisfyingPopOnHover()
                        }
                    }
                    .padding(.bottom, 48)
                }
            }
        }
        .onAppear {
            vm.guidanceMessage = breakType.randomGuidanceMessage()
            vm.startPauseCountdown()
        }
    }
    }
}
