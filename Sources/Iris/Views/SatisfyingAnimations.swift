import SwiftUI
import AppKit
import Lottie

// MARK: - 1. Official Airbnb Lottie SwiftUI Bridge
public struct LottieView: NSViewRepresentable {
    let animationName: String
    var loopMode: LottieLoopMode = .loop
    var speed: CGFloat = 1.0

    public init(name: String, loopMode: LottieLoopMode = .loop, speed: CGFloat = 1.0) {
        self.animationName = name
        self.loopMode = loopMode
        self.speed = speed
    }

    public func makeNSView(context: Context) -> LottieAnimationView {
        let animView = LottieAnimationView()
        animView.contentMode = .scaleAspectFit
        animView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        animView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        animView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        animView.setContentHuggingPriority(.defaultLow, for: .vertical)

        if let anim = resolveAnimation(name: animationName) {
            animView.animation = anim
            animView.loopMode = loopMode
            animView.animationSpeed = speed
            animView.play()
        }

        return animView
    }

    public func updateNSView(_ animView: LottieAnimationView, context: Context) {
        if animView.animation == nil {
            if let anim = resolveAnimation(name: animationName) {
                animView.animation = anim
                animView.loopMode = loopMode
                animView.animationSpeed = speed
                animView.play()
            }
        }
    }

    private func resolveAnimation(name: String) -> LottieAnimation? {
        let safeName = name.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "", options: .regularExpression)
        guard !safeName.isEmpty else { return nil }

        // 1. Bundle.main in Animations subdirectory
        if let path = Bundle.main.path(forResource: safeName, ofType: "json", inDirectory: "Animations"),
           let anim = LottieAnimation.filepath(path) {
            return anim
        }
        // 2. Bundle.main at root
        if let path = Bundle.main.path(forResource: safeName, ofType: "json"),
           let anim = LottieAnimation.filepath(path) {
            return anim
        }
        // 3. Bundle.module in SPM resource bundle
        if let modulePath = Bundle.module.path(forResource: safeName, ofType: "json", inDirectory: "Animations")
            ?? Bundle.module.path(forResource: safeName, ofType: "json"),
           let anim = LottieAnimation.filepath(modulePath) {
            return anim
        }
        // 4. Fallback search inside app bundle Resources directory
        if let resURL = Bundle.main.resourceURL {
            let animURL = resURL.appendingPathComponent("Animations/\(safeName).json")
            if FileManager.default.fileExists(atPath: animURL.path), let anim = LottieAnimation.filepath(animURL.path) {
                return anim
            }
        }
        #if DEBUG
        let relPath = "Sources/Iris/Resources/Animations/\(safeName).json"
        if FileManager.default.fileExists(atPath: relPath) {
            return LottieAnimation.filepath(relPath)
        }
        #endif
        return nil
    }
}

// MARK: - 2. Pow-Style Satisfying Confetti & Sparkles Particle Explosion
public struct ParticleItem: Identifiable {
    public let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var scale: CGFloat
    var rotation: Double
    var vr: Double
    var color: Color
    var opacity: Double
}

final class PowParticleViewModel: ObservableObject {
    @Published var particles: [ParticleItem] = []
    private var timer: Timer?

    deinit {
        timer?.invalidate()
    }

    func spawnBurst() {
        let colors: [Color] = [
            Color(red: 0.98, green: 0.35, blue: 0.58),
            Color(red: 0.20, green: 0.85, blue: 0.65),
            Color(red: 0.25, green: 0.70, blue: 1.00),
            Color(red: 1.00, green: 0.80, blue: 0.25),
            Color(red: 0.85, green: 0.50, blue: 1.00),
            .white
        ]

        var newParticles: [ParticleItem] = []
        for _ in 0..<32 {
            let angle = Double.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: 4...13)
            newParticles.append(
                ParticleItem(
                    x: 24,
                    y: 24,
                    vx: cos(angle) * speed,
                    vy: sin(angle) * speed,
                    scale: CGFloat.random(in: 0.6...1.4),
                    rotation: Double.random(in: 0...360),
                    vr: Double.random(in: -15...15),
                    color: colors.randomElement() ?? .white,
                    opacity: 1.0
                )
            )
        }
        self.particles = newParticles

        var ticks = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { [weak self] t in
            guard let self = self else {
                t.invalidate()
                return
            }
            ticks += 1
            var updated: [ParticleItem] = []
            for var p in self.particles {
                p.x += p.vx
                p.y += p.vy
                p.vy += 0.35 // Gravity
                p.vx *= 0.94 // Air drag
                p.vy *= 0.94
                p.rotation += p.vr
                p.opacity = max(0, p.opacity - 0.025)
                if p.opacity > 0.05 {
                    updated.append(p)
                }
            }
            self.particles = updated
            if ticks >= 45 || self.particles.isEmpty {
                t.invalidate()
                self.particles = []
            }
        }
    }
}

public struct PowParticleBurstView: View {
    let isTriggered: Bool
    @StateObject private var vm = PowParticleViewModel()

    public init(isTriggered: Bool) {
        self.isTriggered = isTriggered
    }

    public var body: some View {
        ZStack {
            ForEach(vm.particles) { p in
                ZStack {
                    if p.id.uuidString.first?.isLetter == true {
                        Circle()
                            .fill(p.color)
                            .frame(width: 8 * p.scale, height: 8 * p.scale)
                    } else {
                        Image(systemName: "sparkle")
                            .font(.system(size: 10 * p.scale))
                            .foregroundColor(p.color)
                    }
                }
                .rotationEffect(.degrees(p.rotation))
                .position(x: p.x, y: p.y)
                .opacity(p.opacity)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: isTriggered) { triggered in
            if triggered {
                vm.spawnBurst()
            }
        }
    }
}

// MARK: - 3. Pow-Style Liquid Ripple Shockwave
final class PowRippleViewModel: ObservableObject {
    @Published var rippleScale: CGFloat = 0.5
    @Published var rippleOpacity: Double = 0.0

    func trigger() {
        rippleScale = 0.6
        rippleOpacity = 0.9
        withAnimation(.easeOut(duration: 0.5)) {
            rippleScale = 1.9
            rippleOpacity = 0.0
        }
    }
}

public struct PowRippleView: View {
    let isTriggered: Bool
    @StateObject private var vm = PowRippleViewModel()

    public init(isTriggered: Bool) {
        self.isTriggered = isTriggered
    }

    public var body: some View {
        Circle()
            .stroke(
                LinearGradient(
                    colors: [Color.cyan.opacity(0.8), Color.mint.opacity(0.4), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 2.5
            )
            .scaleEffect(vm.rippleScale)
            .opacity(vm.rippleOpacity)
            .allowsHitTesting(false)
            .onChange(of: isTriggered) { triggered in
                if triggered {
                    vm.trigger()
                }
            }
    }
}

// MARK: - 4. Rive-Style Interactive Physics Squash & Stretch
final class RiveHoverViewModel: ObservableObject {
    @Published var scaleX: CGFloat = 1.0
    @Published var scaleY: CGFloat = 1.0

    func setHovered(_ hovering: Bool) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.52)) {
            if hovering {
                scaleX = 1.05
                scaleY = 0.96
            } else {
                scaleX = 1.0
                scaleY = 1.0
            }
        }
    }
}

public struct RiveInteractiveModifier: ViewModifier {
    @StateObject private var vm = RiveHoverViewModel()

    public func body(content: Content) -> some View {
        content
            .scaleEffect(x: vm.scaleX, y: vm.scaleY)
            .onHover { hovering in
                vm.setHovered(hovering)
            }
    }
}

// MARK: - 5. View Extensions
public extension View {
    func satisfyingPopOnHover() -> some View {
        self.modifier(RiveInteractiveModifier())
    }

    func withPowBurst(isTriggered: Bool) -> some View {
        self.overlay(
            PowParticleBurstView(isTriggered: isTriggered)
        )
    }

    func withPowRipple(isTriggered: Bool) -> some View {
        self.overlay(
            PowRippleView(isTriggered: isTriggered)
        )
    }
}
