import SwiftUI
import AppKit

public struct WellnessReminderItem: Identifiable, Equatable {
    public let id = UUID()
    public let title: String
    public let icon: String
    public let kind: String

    public init(title: String, icon: String, kind: String) {
        self.title = title
        self.icon = icon
        self.kind = kind
    }
}

final class WellnessReminderViewModel: ObservableObject {
    @Published var holdProgress: Double = 0.0
    @Published var isHolding: Bool = false
    @Published var orbWobble: CGFloat = 0.0
    @Published var orbScale: CGFloat = 0.0
    @Published var orbOpacity: Double = 0.0
    @Published var pillScale: CGFloat = 0.0
    @Published var pillOpacity: Double = 0.0
    @Published var isBlinking: Bool = false
    @Published var postureOffset: CGFloat = 0.0
    @Published var isCompletedTriggered: Bool = false
    var holdTimer: Timer?

    deinit {
        holdTimer?.invalidate()
    }

    func triggerCompletionBurst() {
        isCompletedTriggered = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.isCompletedTriggered = false
        }
    }
}

// MARK: - Animated Blinking Eyelashes Vector View (Matches Video 1)
struct BlinkingEyeView: View {
    let isBlinking: Bool

    var body: some View {
        HStack(spacing: 8) {
            singleEye
            singleEye
        }
    }

    private var singleEye: some View {
        ZStack {
            if isBlinking {
                // Closed eyelid arc with cute eyelashes
                Path { path in
                    path.move(to: CGPoint(x: 2, y: 10))
                    path.addQuadCurve(to: CGPoint(x: 18, y: 10), control: CGPoint(x: 10, y: 15))
                    path.move(to: CGPoint(x: 6, y: 13))
                    path.addLine(to: CGPoint(x: 4, y: 17))
                    path.move(to: CGPoint(x: 10, y: 14))
                    path.addLine(to: CGPoint(x: 10, y: 19))
                    path.move(to: CGPoint(x: 14, y: 13))
                    path.addLine(to: CGPoint(x: 16, y: 17))
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 20, height: 20)
            } else {
                // Open stylized eye with eyelid curves
                Path { path in
                    path.move(to: CGPoint(x: 2, y: 10))
                    path.addQuadCurve(to: CGPoint(x: 18, y: 10), control: CGPoint(x: 10, y: 4))
                    path.addQuadCurve(to: CGPoint(x: 2, y: 10), control: CGPoint(x: 10, y: 16))
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .overlay(
                    Circle()
                        .fill(Color.white)
                        .frame(width: 5, height: 5)
                )
                .frame(width: 20, height: 20)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isBlinking)
    }
}

public struct WellnessReminderFloatingView: View {
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = WellnessReminderViewModel()

    let items: [WellnessReminderItem]
    let onComplete: (WellnessReminderItem) -> Void
    let onDismissAll: () -> Void

    public init(
        items: [WellnessReminderItem],
        onComplete: @escaping (WellnessReminderItem) -> Void,
        onDismissAll: @escaping () -> Void
    ) {
        self.items = items
        self.onComplete = onComplete
        self.onDismissAll = onDismissAll
    }

    public var body: some View {
        Group {
            switch settings.reminderAnimation {
            case "orb":
                centerExpandingOrbStyle
            case "held":
                heldButtonStyle
            case "combined":
                combinedStackStyle
            default: // "pill"
                liquidGlassPillStyle
            }
        }
    }

    // MARK: - 1. Center Expanding Liquid Glass Orb (Matches Videos 1 & 2)
    private var centerExpandingOrbStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink")

        return Button(action: {
            AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                vm.orbScale = 0.0
                vm.orbOpacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                onComplete(item)
            }
        }) {
            VStack(spacing: 12) {
                ZStack {
                    // Outer Concentric Liquid Glass Ring
                    Circle()
                        .fill(.ultraThinMaterial.opacity(0.85))
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.65), Color.white.opacity(0.15), Color.cyan.opacity(0.35)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(color: Color.black.opacity(0.35), radius: 20, y: 10)

                    // Inner Vibrant Sunset Badge (Matches Screenshot & Videos: Pink-Orange Gradient)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.95, green: 0.32, blue: 0.58),
                                    Color(red: 0.98, green: 0.55, blue: 0.22)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .shadow(color: Color(red: 0.95, green: 0.32, blue: 0.58).opacity(0.45), radius: 12, y: 5)

                    // Center Animated Vector Glyphs with Airbnb Lottie
                    if item.kind == "blink" {
                        LottieView(name: "blink", speed: 1.2)
                            .frame(width: 48, height: 48)
                    } else if item.kind == "posture" {
                        LottieView(name: "posture", speed: 1.0)
                            .frame(width: 44, height: 44)
                    } else if item.kind == "water" {
                        LottieView(name: "water", speed: 1.0)
                            .frame(width: 46, height: 46)
                    } else {
                        Image(systemName: item.icon)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .withPowBurst(isTriggered: vm.isCompletedTriggered)
                .withPowRipple(isTriggered: vm.isCompletedTriggered)
                .satisfyingPopOnHover()

                // Floating Title Pill beneath orb
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .liquidGlassCapsule()
                    .shadow(color: Color.black.opacity(0.25), radius: 10, y: 5)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(vm.orbScale)
        .opacity(vm.orbOpacity)
        .onAppear {
            // Expand from center with liquid glass spring
            vm.orbScale = 0.0
            vm.orbOpacity = 0.0
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                vm.orbScale = 1.0
                vm.orbOpacity = 1.0
            }

            // Blinking eyes animation sequence
            if item.kind == "blink" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    vm.isBlinking = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    vm.isBlinking = false
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    vm.isBlinking = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.1) {
                    vm.isBlinking = false
                }
            } else if item.kind == "posture" {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    vm.postureOffset = -8.0
                }
            }

            // Auto-collapse and dismiss after 2.9 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.9) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    vm.orbScale = 0.0
                    vm.orbOpacity = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onComplete(item)
                }
            }
        }
    }

    // MARK: - 1. Liquid Glass Pill (Center-Expanding Spring Animation)
    private var liquidGlassPillStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return HStack(spacing: 12) {
            // Main Text Capsule with Apple Liquid Glass & Lottie Icon
            HStack(spacing: 12) {
                if item.kind == "water" {
                    LottieView(name: "water", speed: 1.0)
                        .frame(width: 24, height: 24)
                } else if item.kind == "blink" {
                    LottieView(name: "blink", speed: 1.2)
                        .frame(width: 24, height: 24)
                } else if item.kind == "posture" {
                    LottieView(name: "posture", speed: 1.0)
                        .frame(width: 24, height: 24)
                } else {
                    Image(systemName: item.icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                }

                Text(item.title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                ZStack {
                    Capsule()
                        .fill(.ultraThinMaterial)
                    Capsule()
                        .fill(Color.black.opacity(0.55))
                    // Subtle chromatic rainbow reflection at bottom edge
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.clear, Color.clear, Color.cyan.opacity(0.15), Color.purple.opacity(0.12)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.50), Color.white.opacity(0.15), Color.cyan.opacity(0.35), Color.white.opacity(0.25)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                }
            )

            // Circular Checkmark Button with Pow Particle Burst & Liquid Glass Ripple
            Button(action: {
                vm.triggerCompletionBurst()
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    vm.pillScale = 0.0
                    vm.pillOpacity = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onComplete(item)
                }
            }) {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                    Circle()
                        .fill(Color.black.opacity(0.55))
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.50), Color.white.opacity(0.15), Color.white.opacity(0.25)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: 48, height: 48)
                .withPowBurst(isTriggered: vm.isCompletedTriggered)
                .withPowRipple(isTriggered: vm.isCompletedTriggered)
                .satisfyingPopOnHover()
            }
            .buttonStyle(.plain)
        }
        .shadow(color: Color.black.opacity(0.35), radius: 20, x: 0, y: 10)
        .scaleEffect(vm.pillScale, anchor: .center)
        .opacity(vm.pillOpacity)
        .onAppear {
            vm.pillScale = 0.0
            vm.pillOpacity = 0.0
            withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) {
                vm.pillScale = 1.0
                vm.pillOpacity = 1.0
            }
        }
    }

    // MARK: - 2. Glowing Glass Orb (Video 4 Iris GlassOrb)
    private var glassOrbStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return VStack(spacing: 12) {
            // Wobbling Refractive Glass Orb
            ZStack {
                // Outer Chromatic Ripple Glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.teal.opacity(0.4), Color.purple.opacity(0.2), Color.clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: 55
                        )
                    )
                    .frame(width: 90, height: 90)
                    .scaleEffect(1.0 + (sin(vm.orbWobble * 3) * 0.08))

                // Glass Sphere Surface
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.7), Color.teal.opacity(0.4), Color.purple.opacity(0.5)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(color: Color.teal.opacity(0.4), radius: 12, x: 0, y: 4)

                // Specular Light Glint
                Circle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: 14, height: 10)
                    .offset(x: -14, y: -16)
                    .blur(radius: 1)

                // Center Icon
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    vm.orbWobble = 1.0
                }
            }

            // Expandable Text Label
            HStack(spacing: 8) {
                Text(item.title)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white)

                Button(action: {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    onComplete(item)
                }) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.teal)
                        .font(.system(size: 16))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .liquidGlassCapsule()
        }
    }

    // MARK: - 3. Hold-to-Complete Button (Video 3)
    private var heldButtonStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(item.title)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .liquidGlassCapsule()

            // Hold-to-complete circular ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 3)
                    .frame(width: 44, height: 44)

                Circle()
                    .trim(from: 0, to: vm.holdProgress)
                    .stroke(Color.teal, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(-90))

                Image(systemName: vm.isHolding ? "hourglass" : "hand.tap.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .frame(width: 44, height: 44)
            .background(Circle().fill(Color.white.opacity(0.12)))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !vm.isHolding {
                            startHold(item: item)
                        }
                    }
                    .onEnded { _ in
                        cancelHold()
                    }
            )
        }
    }

    // MARK: - 4. Combined Multi-Reminder Stack (Video 1)
    private var combinedStackStyle: some View {
        VStack(spacing: 10) {
            ForEach(items) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)

                    Text(item.title)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white)

                    Spacer()

                    Button(action: {
                        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                        onComplete(item)
                    }) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Color.white.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .liquidGlassCapsule()
            }

            if items.count > 1 {
                Button(action: {
                    AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    onDismissAll()
                }) {
                    Text("Complete All")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 300)
    }

    private func startHold(item: WellnessReminderItem) {
        vm.isHolding = true
        vm.holdProgress = 0.0
        vm.holdTimer?.invalidate()
        let interval = 0.05
        let total = 1.4 // 1.4 seconds to hold

        vm.holdTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak vm] timer in
            guard let vm = vm else {
                timer.invalidate()
                return
            }
            vm.holdProgress += interval / total
            if vm.holdProgress >= 1.0 {
                timer.invalidate()
                vm.isHolding = false
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                onComplete(item)
            }
        }
    }

    private func cancelHold() {
        vm.isHolding = false
        vm.holdProgress = 0.0
        vm.holdTimer?.invalidate()
        vm.holdTimer = nil
    }
}
