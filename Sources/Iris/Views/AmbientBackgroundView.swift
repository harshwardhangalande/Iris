import SwiftUI

final class AmbientBackgroundViewModel: ObservableObject {
    @Published var animate: Bool = false
}

public struct AmbientBackgroundView: View {
    let theme: String
    @StateObject private var vm = AmbientBackgroundViewModel()
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared

    public init(theme: String) {
        self.theme = theme
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.82)
                .ignoresSafeArea()

            switch theme {
            case "liquid-glass":
                liquidGlassTheme
            case "waves":
                wavesTheme
            case "fireflies":
                firefliesTheme
            case "minimal":
                minimalTheme
            default:
                auroraTheme
            }
        }
        .onAppear {
            vm.animate = true
        }
    }

    // MARK: - Liquid Glass Theme (Official Apple Material & Refraction)
    private var liquidGlassTheme: some View {
        ZStack {
            if glassManager.isReduceTransparencyActive {
                Color.black.opacity(0.95)
            } else {
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.18 * glassManager.effectiveIntensity),
                        Color.cyan.opacity(0.15 * glassManager.effectiveIntensity),
                        Color.clear
                    ],
                    center: vm.animate ? .topLeading : .bottomTrailing,
                    startRadius: 50,
                    endRadius: 700
                )
                .animation(.easeInOut(duration: 9.0).repeatForever(autoreverses: true), value: vm.animate)

                RadialGradient(
                    colors: [
                        Color.indigo.opacity(0.20 * glassManager.effectiveIntensity),
                        Color.blue.opacity(0.12 * glassManager.effectiveIntensity),
                        Color.clear
                    ],
                    center: vm.animate ? .bottomLeading : .topTrailing,
                    startRadius: 80,
                    endRadius: 800
                )
                .animation(.easeInOut(duration: 11.0).repeatForever(autoreverses: true), value: vm.animate)

                ForEach(0..<4) { i in
                    Circle()
                        .fill(Color.white.opacity(0.06 * glassManager.effectiveIntensity))
                        .frame(width: CGFloat(300 + i * 100), height: CGFloat(300 + i * 100))
                        .offset(
                            x: vm.animate ? CGFloat((i % 2 == 0 ? 1 : -1) * 80) : CGFloat((i % 2 == 0 ? -1 : 1) * 80),
                            y: vm.animate ? CGFloat((i % 3 == 0 ? 1 : -1) * 60) : CGFloat((i % 3 == 0 ? -1 : 1) * 60)
                        )
                        .blur(radius: 60)
                        .animation(
                            .easeInOut(duration: Double(7 + i * 2))
                                .repeatForever(autoreverses: true),
                            value: vm.animate
                        )
                }
            }
        }
        .liquidGlassRounded(cornerRadius: 0)
    }

    // MARK: - Aurora Theme
    private var auroraTheme: some View {
        ZStack {
            RadialGradient(
                colors: [Color.cyan.opacity(0.28), Color.purple.opacity(0.22), Color.clear],
                center: vm.animate ? .topLeading : .bottomTrailing,
                startRadius: 80,
                endRadius: 650
            )
            .animation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true), value: vm.animate)

            RadialGradient(
                colors: [Color.mint.opacity(0.24), Color.blue.opacity(0.18), Color.clear],
                center: vm.animate ? .bottomLeading : .topTrailing,
                startRadius: 100,
                endRadius: 750
            )
            .animation(.easeInOut(duration: 10.0).repeatForever(autoreverses: true), value: vm.animate)

            RadialGradient(
                colors: [Color.indigo.opacity(0.25), Color.clear],
                center: .center,
                startRadius: 150,
                endRadius: 800
            )
        }
        .blur(radius: 40)
    }

    // MARK: - Waves Theme
    private var wavesTheme: some View {
        ZStack {
            ForEach(0..<3) { i in
                WaveShape(offset: vm.animate ? 1.0 : 0.0, waveCount: Double(i + 2))
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.blue.opacity(0.12 + Double(i) * 0.04),
                                Color.teal.opacity(0.08 + Double(i) * 0.03),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .animation(
                        .easeInOut(duration: Double(6 + i * 2))
                            .repeatForever(autoreverses: true),
                        value: vm.animate
                    )
            }
        }
        .blur(radius: 20)
    }

    // MARK: - Fireflies Theme
    private var firefliesTheme: some View {
        ZStack {
            ForEach(0..<18) { i in
                Circle()
                    .fill(Color(red: 0.8, green: 0.95, blue: 0.4).opacity(vm.animate ? 0.45 : 0.08))
                    .frame(width: CGFloat(6 + (i % 5) * 3), height: CGFloat(6 + (i % 5) * 3))
                    .blur(radius: 3)
                    .offset(
                        x: CGFloat((i * 97) % 700 - 350) + (vm.animate ? CGFloat((i % 7) * 20 - 60) : 0),
                        y: CGFloat((i * 131) % 500 - 250) + (vm.animate ? CGFloat((i % 5) * 25 - 50) : 0)
                    )
                    .animation(
                        .easeInOut(duration: Double(3 + (i % 4)))
                            .repeatForever(autoreverses: true),
                        value: vm.animate
                    )
            }
        }
    }

    // MARK: - Minimal Theme
    private var minimalTheme: some View {
        Rectangle()
            .liquidGlassRounded(cornerRadius: 0)
            .opacity(0.9)
    }
}

// Wave helper for smooth wavy curves
struct WaveShape: Shape {
    var offset: Double
    var waveCount: Double

    var animatableData: Double {
        get { offset }
        set { offset = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.height * 0.55
        path.move(to: CGPoint(x: 0, y: midY))

        for x in stride(from: 0, through: rect.width, by: 4) {
            let relativeX = x / rect.width
            let sine = sin(relativeX * .pi * waveCount + offset * .pi * 2)
            let y = midY + CGFloat(sine) * (rect.height * 0.12)
            path.addLine(to: CGPoint(x: x, y: y))
        }

        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}
