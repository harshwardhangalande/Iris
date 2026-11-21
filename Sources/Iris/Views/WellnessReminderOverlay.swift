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
    @Published var orbScale: CGFloat = 1.0
    var holdTimer: Timer?

    deinit {
        holdTimer?.invalidate()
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
                glassOrbStyle
            case "held":
                heldButtonStyle
            case "combined":
                combinedStackStyle
            default: // "pill"
                liquidGlassPillStyle
            }
        }
    }

    // MARK: - 1. Liquid Glass Pill (Screenshot 1 & Video 2)
    private var liquidGlassPillStyle: some View {
        let item = items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        return HStack(spacing: 12) {
            // Main Text Capsule
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(item.title)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .liquidGlassCapsule()

            // Circular Checkmark Button
            Button(action: {
                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                onComplete(item)
            }) {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.white.opacity(0.12)))
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .shadow(color: Color.black.opacity(0.25), radius: 16, x: 0, y: 8)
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
