import SwiftUI

// MARK: - Orb Palette Preset (Default Ergonomic Iris Theme vs. Reference Comparison)
public enum OrbColorPreset: String, CaseIterable, Identifiable, Equatable, Sendable {
    case irisTheme = "irisTheme"
    case reference = "reference"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .irisTheme: return "Iris Theme"
        case .reference: return "Reference"
        }
    }

    public var subtitle: String {
        switch self {
        case .irisTheme: return "Active Iris color palette"
        case .reference: return "Magenta-coral-orange reference"
        }
    }
}

public struct OrbVisualPalette: Sendable {
    public let orbGradientStops: [Color]
    public let iconInk: Color
    public let darkGlassOverlayColor: Color
    public let glassHairlineBorder: Color

    public static func resolve(
        preset: OrbColorPreset,
        colorTheme: IrisColorTheme,
        kind: String,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) -> OrbVisualPalette {
        let hairlineAlpha = increaseContrast ? 0.56 : 0.16
        let darkGlassTint: Color = reduceTransparency
            ? Color(.sRGB, red: 0.11, green: 0.10, blue: 0.12, opacity: 0.96)
            : (preset == .reference
                ? Color(.sRGB, red: 0.05, green: 0.03, blue: 0.04, opacity: 0.42)
                : Color(.sRGB, red: 0.08, green: 0.095, blue: 0.125, opacity: 0.46))

        if preset == .reference {
            if kind == "blink" {
                return OrbVisualPalette(
                    orbGradientStops: [
                        Color(.sRGB, red: 0.906, green: 0.349, blue: 0.776, opacity: 1.0), // #E759C6 orchid (bottom-left)
                        Color(.sRGB, red: 0.910, green: 0.333, blue: 0.729, opacity: 1.0), // #E855BA hot pink mid
                        Color(.sRGB, red: 0.922, green: 0.443, blue: 0.188, opacity: 1.0)  // #EB7130 warm orange (top-right)
                    ],
                    iconInk: Color(.sRGB, red: 0.204, green: 0.078, blue: 0.306, opacity: 1.0), // #34144E very dark indigo
                    darkGlassOverlayColor: darkGlassTint,
                    glassHairlineBorder: Color.white.opacity(hairlineAlpha)
                )
            }
            return OrbVisualPalette(
                orbGradientStops: [
                    Color(.sRGB, red: 0.914, green: 0.333, blue: 0.718, opacity: 1.0), // #E955B7 orchid magenta (bottom-left)
                    Color(.sRGB, red: 0.961, green: 0.349, blue: 0.427, opacity: 1.0), // #F5596D coral mid
                    Color(.sRGB, red: 1.000, green: 0.553, blue: 0.278, opacity: 1.0)  // #FF8D47 warm orange (top-right)
                ],
                iconInk: Color(.sRGB, red: 0.145, green: 0.027, blue: 0.067, opacity: 1.0), // near-black maroon
                darkGlassOverlayColor: darkGlassTint,
                glassHairlineBorder: Color.white.opacity(hairlineAlpha)
            )
        }

        let p = colorTheme.palette
        let stops: [Color]
        switch kind {
        case "posture":
            stops = [p.primary, p.secondary.opacity(0.95), Color(.sRGB, red: 1.0, green: 0.86, blue: 0.52, opacity: 1.0)]
        case "water":
            stops = [p.skyBevel, p.sky, Color(.sRGB, red: 0.58, green: 0.90, blue: 1.0, opacity: 1.0)]
        case "breath":
            stops = [p.grapeBevel, p.grape, p.primary]
        case "stretch":
            stops = [p.softAlert, p.secondary, Color(.sRGB, red: 1.0, green: 0.84, blue: 0.48, opacity: 1.0)]
        default: // "blink"
            stops = [p.primary, p.sky, Color(.sRGB, red: 0.72, green: 0.96, blue: 0.88, opacity: 1.0)]
        }

        return OrbVisualPalette(
            orbGradientStops: stops,
            iconInk: Color(.sRGB, red: 0.04, green: 0.07, blue: 0.09, opacity: 1.0),
            darkGlassOverlayColor: darkGlassTint,
            glassHairlineBorder: Color.white.opacity(hairlineAlpha)
        )
    }
}

// MARK: - Single-Clock Animation Frame State
public struct PostureRiseOrbState: Equatable, Sendable {
    public let time: TimeInterval
    public let discScale: CGFloat               // 0 -> ~1.16 -> 1.20 -> 1.28 (2.4s) -> 0 (3.0s) in multiples of d
    public let discOpacity: Double              // 0...1
    public let orbScale: CGFloat                // 0 -> 0.60 (0.5s) -> ~1.11 (0.67s) -> 1.0 (0.9s) -> 0 (2.27s)
    public let orbOpacity: Double               // 0...1 (dim ~0.55 at 0.50s, full 1.0 by 0.62s)
    public let orbYNormalized: CGFloat          // 0 (bottom start) -> 1 (top settled target)
    public let capsuleLengthFactor: CGFloat     // ~1.18 (ring) -> ~2.50 (peak at ~1.2s) -> ~1.18 (settled by 2.0s)
    public let capsuleWidthFactor: CGFloat      // ~1.18 -> ~1.22 during stretch -> ~1.18
    public let iconMorphProgress: CGFloat       // 0 (chevron) -> ~0.42 (bar ~1.17s) -> 1.0 (up arrow ~1.50s)
    public let waterFillLevel: CGFloat          // 0.24 -> 0.92 for water reminders
    public let breathScale: CGFloat             // ~0.88...1.14 for breath reminders
    public let stretchReach: CGFloat            // 0...1 for stretch reminders
    public let blinkState: BlinkOrbEyeState     // blink icon scene state (chevron -> squash -> double-blink -> happy arcs)
    public let isFinished: Bool
}

// MARK: - Deterministic Single-Clock Physics & Storyboard Engine
public enum PostureRiseOrbKinematics {
    public static let totalDuration: TimeInterval = 3.00
    public static let parkHoldTime: TimeInterval = 2.05
    public static let exitStartTime: TimeInterval = 2.20
    public static let hapticPopTime: TimeInterval = 0.60

    public static let preferredLiveTravelDistance: CGFloat = 140.0
    public static let settledOrbDiameter: CGFloat = 34.0

    /// Evaluates complete storyboard state from a single monotonic clock `t` across all pluggable icon scenes.
    /// Relative scales are normalized against settled orb diameter `d = 1.0`.
    public static func state(at t: TimeInterval, kind: String = "posture", reduceMotion: Bool = false) -> PostureRiseOrbState {
        let clampedT = max(0.0, t)
        let sceneKind = OrbIconSceneKind.from(kind: kind)
        let isPosture = (sceneKind == .posture)

        if reduceMotion {
            // Reduce Motion: simple fade-in (0.18s), hold settled icon (happy arcs for Blink, up-arrow for Posture), simple fade-out (2.82..3.00s).
            if clampedT >= totalDuration {
                return PostureRiseOrbState(
                    time: clampedT,
                    discScale: 0,
                    discOpacity: 0,
                    orbScale: 0,
                    orbOpacity: 0,
                    orbYNormalized: 1.0,
                    capsuleLengthFactor: 1.12,
                    capsuleWidthFactor: 1.12,
                    iconMorphProgress: 1.0,
                    waterFillLevel: 0.72,
                    breathScale: 1.0,
                    stretchReach: 1.0,
                    blinkState: .restingHappyArcs,
                    isFinished: true
                )
            }
            let fadeIn = smoothstep(0.0, 0.18, clampedT)
            let fadeOut = 1.0 - smoothstep(2.82, totalDuration, clampedT)
            let alpha = min(fadeIn, fadeOut)
            return PostureRiseOrbState(
                time: clampedT,
                discScale: 1.12,
                discOpacity: alpha,
                orbScale: 1.0,
                orbOpacity: alpha,
                orbYNormalized: 1.0,
                capsuleLengthFactor: 1.12,
                capsuleWidthFactor: 1.12,
                iconMorphProgress: 1.0,
                waterFillLevel: 0.72,
                breathScale: 1.0,
                stretchReach: 1.0,
                blinkState: .restingHappyArcs,
                isFinished: false
            )
        }

        // 1. Outer Dark Glass Disc Scale & Opacity (0.03..0.40s tiny speck grow; 2.24..2.42s swell; 2.42..3.00s shrink ease-out)
        let discScale: Double
        let discOpacity: Double
        if clampedT < 0.03 {
            discScale = 0.0
            discOpacity = 0.0
        } else if clampedT < 0.40 {
            let u = (clampedT - 0.03) / 0.37
            let e = 1.0 - pow(1.0 - u, 1.85)
            discScale = 0.04 + 1.12 * e // ~0.40d at 0.10s, settling at 1.16d by 0.40s
            discOpacity = smoothstep(0.03, 0.10, clampedT)
        } else if clampedT < 2.24 {
            let popHalo = (clampedT < 0.90) ? 0.04 * smoothstep(0.50, 0.72, clampedT) : 0.03
            discScale = 1.16 + popHalo
            discOpacity = 1.0
        } else if clampedT < 2.42 {
            // Subtle swell peaking ~1.28d around 2.40s
            let u = smoothstep(2.24, 2.42, clampedT)
            discScale = 1.19 + 0.09 * u
            discOpacity = 1.0
        } else if clampedT < totalDuration {
            // Smooth ease-out shrink to speck by 3.00s
            let u = (clampedT - 2.42) / (totalDuration - 2.42)
            let shrinkEase = 1.0 - pow(1.0 - u, 2.15)
            discScale = max(0.0, 1.28 * (1.0 - shrinkEase))
            discOpacity = max(0.0, 1.0 - smoothstep(2.74, totalDuration, clampedT))
        } else {
            discScale = 0.0
            discOpacity = 0.0
        }

        // 2. Inner Orb Scale & Opacity:
        //    0.43..0.50s fades/grows to ~0.60d dim; 0.50..0.90s underdamped pop (peak ~1.113d at 0.67s, ζ=0.57, ω_n≈22.5/16.4 blend);
        //    2.20..2.27s rapid 0.07s pinch to zero.
        let orbScale: Double
        let orbOpacity: Double
        if clampedT < 0.41 {
            orbScale = 0.0
            orbOpacity = 0.0
        } else if clampedT < 0.50 {
            let u = smoothstep(0.41, 0.50, clampedT)
            orbScale = 0.60 * u
            orbOpacity = 0.54 * u
        } else if clampedT < 2.20 {
            let tau = clampedT - 0.50
            let rawPop = underdampedOrbPop(tau: tau)
            orbScale = rawPop
            orbOpacity = 0.54 + 0.46 * smoothstep(0.50, 0.60, clampedT)
        } else if clampedT < 2.27 {
            let u = (clampedT - 2.20) / 0.07
            let easeIn = u * u * u
            orbScale = max(0.0, 1.0 - easeIn)
            orbOpacity = max(0.0, 1.0 - smoothstep(2.21, 2.27, clampedT))
        } else {
            orbScale = 0.0
            orbOpacity = 0.0
        }

        // 3. Critically Damped Vertical Rise (0.90..2.10s, p(τ) = 1 - (1 + ωτ)e^(-ωτ), ω = 6.7 rad/s)
        //    Only Posture rises; other reminder kinds anchor cleanly at the destination.
        let orbYNormalized: Double
        let capsuleLengthFactor: Double
        let capsuleWidthFactor: Double

        if isPosture {
            let rise = criticallyDampedRise(at: clampedT)
            orbYNormalized = clampedT >= 2.10 ? 1.0 : rise

            if clampedT <= 0.90 || clampedT >= 2.02 {
                capsuleLengthFactor = discScale
                capsuleWidthFactor = discScale
            } else {
                // Dark capsule stretches downward below orb peaking ~2.50d long × 1.22d wide around 1.20s,
                // then contracts into circular ring around orb by 2.00s.
                let stretchEnvelope = Self.postureCapsuleStretchEnvelope(at: clampedT)
                capsuleLengthFactor = 1.18 + 1.32 * stretchEnvelope
                capsuleWidthFactor = 1.18 + 0.04 * stretchEnvelope
            }
        } else {
            orbYNormalized = 1.0
            capsuleLengthFactor = discScale
            capsuleWidthFactor = discScale
        }

        // 4. Posture Icon Morph p ∈ [0, 1] (0.97..1.50s; p≈0.42 vertical bar around 1.17s)
        let iconMorph: Double
        if !isPosture {
            iconMorph = 1.0
        } else if clampedT <= 0.95 {
            iconMorph = 0.0
        } else if clampedT < 1.17 {
            let u = (clampedT - 0.95) / (1.17 - 0.95)
            let eased = u * u * (3.0 - 2.0 * u)
            iconMorph = 0.42 * eased
        } else if clampedT < 1.50 {
            let u = min(max((clampedT - 1.17) / (1.50 - 1.17), 0.0), 1.0)
            // Responsive progressive open out of the 1.17s bar matching 1.23s/1.30s/1.37s/1.50s
            let eased = pow(u, 0.78)
            iconMorph = 0.42 + 0.58 * eased
        } else {
            iconMorph = 1.0
        }

        // 5. Meaning-Matched Non-Posture Secondary Motions (0.90..2.20s)
        let waterFill: Double = {
            guard kind == "water" else { return 0.75 }
            if clampedT <= 0.90 { return 0.24 }
            let u = smoothstep(0.90, 1.65, clampedT)
            let settleRipple = sin((clampedT - 0.90) * 7.5) * 0.03 * max(0, 1.0 - (clampedT - 0.90) / 1.1)
            return min(0.95, 0.24 + 0.68 * u + settleRipple)
        }()

        let breathScale: Double = {
            guard kind == "breath" else { return 1.0 }
            if clampedT <= 0.90 || clampedT >= 2.20 { return 1.0 }
            let phase = (clampedT - 0.90) / 1.30
            return 1.0 + 0.16 * sin(phase * .pi)
        }()

        let stretchReach: Double = {
            guard sceneKind == .stretch else { return 0.0 }
            return smoothstep(0.92, 1.60, clampedT)
        }()

        let blinkState = (sceneKind == .blink)
            ? BlinkOrbKinematics.sample(at: clampedT, reduceMotion: false)
            : .restingHappyArcs

        return PostureRiseOrbState(
            time: clampedT,
            discScale: CGFloat(discScale),
            discOpacity: discOpacity,
            orbScale: CGFloat(orbScale),
            orbOpacity: orbOpacity,
            orbYNormalized: CGFloat(orbYNormalized),
            capsuleLengthFactor: CGFloat(capsuleLengthFactor),
            capsuleWidthFactor: CGFloat(capsuleWidthFactor),
            iconMorphProgress: CGFloat(iconMorph),
            waterFillLevel: CGFloat(waterFill),
            breathScale: CGFloat(breathScale),
            stretchReach: CGFloat(stretchReach),
            blinkState: blinkState,
            isFinished: clampedT >= totalDuration
        )
    }

    // MARK: - Underdamped Pop Spring (0.50 -> 0.90s, peak ~1.11d at 0.67s, ζ=0.57, ω_n=22.5)
    private static func underdampedOrbPop(tau: TimeInterval) -> Double {
        let clampedTau = max(0.0, tau)
        // Standard underdamped step parameters ζ = 0.57, ω_n = 22.5 rad/s (M_p = 11.3% at ω_d * t = π).
        // Smoothly maps initial t=0.50s (tau=0) cleanly from 0.60d along an underdamped overshoot envelope
        // hitting ~1.113d at tau = 0.170s (t = 0.67s) and settling at 1.000d by tau = 0.40s (t = 0.90s).
        let zeta = 0.57
        let wn = 22.5
        let wd = wn * sqrt(1.0 - zeta * zeta) // ~18.488 rad/s -> pi/wd = 0.1699s
        let dampingFactor = zeta / sqrt(1.0 - zeta * zeta)

        // Exact unit-step response peaks at tau = 0.1699s with height 1.1130.
        // Pre-advance the rise segment monotonically from 0.60 at tau=0 to join seamlessly at peak tau=0.17s:
        let tauEff: Double
        if clampedTau < 0.17 {
            let frac = clampedTau / 0.17
            // Map tau ∈ [0, 0.17] -> tauEff ∈ [0.0685, 0.1699] smoothly (C1 monotonic from 0.60 -> 1.113)
            let eased = frac + 0.08 * sin(frac * .pi)
            tauEff = 0.0685 + (0.1699 - 0.0685) * min(max(eased, 0.0), 1.0)
        } else {
            tauEff = clampedTau
        }
        return 1.0 - exp(-zeta * wn * tauEff) * (cos(wd * tauEff) + dampingFactor * sin(wd * tauEff))
    }

    // MARK: - Critically Damped Rise p(τ) = 1 - (1 + ωτ)e^(-ωτ), ω = 6.7 rad/s
    private static func criticallyDampedRise(at t: TimeInterval) -> Double {
        guard t > 0.90 else { return 0.0 }
        let w = 6.7
        let tau = t - 0.90
        return min(1.0, max(0.0, 1.0 - (1.0 + w * tau) * exp(-w * tau)))
    }

    // MARK: - Viscous Trailing Capsule Stretch Envelope (peaks ~1.0 at t ≈ 1.20s, hits 0.0 by t = 2.00s)
    private static func postureCapsuleStretchEnvelope(at t: TimeInterval) -> Double {
        guard t > 0.90 && t < 2.00 else { return 0.0 }
        let tau = t - 0.90
        // Asymmetric log-normal / gamma envelope calibrated to peak 1.0 at tau = 0.30s (t = 1.20s),
        // tapering smoothly to 0 by tau = 1.10s (t = 2.00s).
        let rawPeakTau = 0.30
        let alpha = 3.2
        let beta = alpha / rawPeakTau // ~10.67
        let raw = pow(tau, alpha) * exp(-beta * tau)
        let peakVal = pow(rawPeakTau, alpha) * exp(-beta * rawPeakTau)
        let contractTaper = t <= 1.65 ? 1.0 : max(0.0, 1.0 - pow((t - 1.65) / 0.35, 2.0))
        return min(1.0, (raw / peakVal) * contractTaper)
    }

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        guard edge1 > edge0 else { return x >= edge1 ? 1.0 : 0.0 }
        let t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }
}

// MARK: - Custom 3-Stroke Morphing Chevron -> Bar -> Up-Arrow Shape
public struct MorphablePostureArrowShape: Shape {
    /// Progress `p` in [0, 1]:
    /// - 0.00: `^` chevron (arms ±45°)
    /// - 0.42: `|` vertical bar (arms pinched vertical)
    /// - 1.00: `↑` upward arrow (open top arrowhead + lengthened stem)
    public var morphProgress: CGFloat

    public init(morphProgress: CGFloat) {
        self.morphProgress = morphProgress
    }

    public var animatableData: CGFloat {
        get { morphProgress }
        set { morphProgress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        let p = min(max(morphProgress, 0.0), 1.0)
        let w = rect.width
        let h = rect.height
        let split: CGFloat = 0.42

        func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
            a + (b - a) * t
        }
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + nx * w, y: rect.minY + ny * h)
        }

        let halfPi4: CGFloat = .pi / 4.0 // 45°
        let apexY: CGFloat
        let armAngle: CGFloat
        let armLength: CGFloat
        let stemTopY: CGFloat
        let stemBottomY: CGFloat

        if p <= split {
            let u1 = p / split
            let e1 = u1 * u1 * (3.0 - 2.0 * u1)
            apexY = mix(0.34, 0.24, e1)
            armAngle = mix(halfPi4, 0.0, e1)
            armLength = mix(0.44, 0.52, e1)
            // Keep stem collinear and inside the apex until arms converge at u1 -> 1.0
            let revealStem = max(0.0, (e1 - 0.80) / 0.20)
            stemTopY = apexY
            stemBottomY = mix(apexY, apexY + 0.52, revealStem)
        } else {
            let u2 = (p - split) / (1.0 - split)
            // Progressive ease-out opening of arrowhead arms & stem lengthening cleanly visible at 1.23s and 1.30s
            let e2 = 1.0 - pow(1.0 - u2, 1.35)
            apexY = mix(0.24, 0.11, e2)
            armAngle = mix(0.0, halfPi4, e2)
            armLength = mix(0.46, 0.40, e2)
            stemTopY = apexY
            stemBottomY = mix(0.75, 0.89, e2)
        }

        let apex = pt(0.50, apexY)
        let dx = sin(armAngle) * armLength
        let dy = cos(armAngle) * armLength
        let leftTip = pt(0.50 - dx, apexY + dy)
        let rightTip = pt(0.50 + dx, apexY + dy)
        let stemTop = pt(0.50, stemTopY)
        let stemBottom = pt(0.50, stemBottomY)

        var path = Path()
        // Stroke 1: Left arm
        path.move(to: apex)
        path.addLine(to: leftTip)
        // Stroke 2: Right arm
        path.move(to: apex)
        path.addLine(to: rightTip)
        // Stroke 3: Center stem
        path.move(to: stemTop)
        path.addLine(to: stemBottom)
        return path
    }
}

// MARK: - Water Fill Custom Icon (Shared Appear/Pop Choreography + Liquid Level Rise)
public struct WaterFillOrbIconView: View {
    let fillLevel: CGFloat
    let iconSize: CGFloat
    let inkColor: Color

    public init(fillLevel: CGFloat, iconSize: CGFloat, inkColor: Color) {
        self.fillLevel = min(max(fillLevel, 0.0), 1.0)
        self.iconSize = iconSize
        self.inkColor = inkColor
    }

    public var body: some View {
        ZStack {
            Image(systemName: "drop")
                .font(.system(size: iconSize, weight: .bold))
                .foregroundColor(inkColor)

            Image(systemName: "drop.fill")
                .font(.system(size: iconSize, weight: .bold))
                .foregroundColor(inkColor)
                .mask(
                    GeometryReader { geo in
                        let clampedFill = min(max(fillLevel, 0.0), 1.0)
                        let fillHeight = geo.size.height * clampedFill
                        Rectangle()
                            .frame(width: geo.size.width, height: fillHeight)
                            .position(x: geo.size.width * 0.5, y: geo.size.height - fillHeight * 0.5)
                    }
                )
        }
        .frame(width: iconSize, height: iconSize)
    }
}

// MARK: - Overhead Reach Stretch Icon (Shared Appear/Pop + Upward Arm Reach)
public struct StretchReachOrbIconView: View {
    let reachProgress: CGFloat // 0 = elbows relaxed at sides, 1 = tall overhead V-reach
    let iconSize: CGFloat
    let inkColor: Color

    public init(reachProgress: CGFloat, iconSize: CGFloat, inkColor: Color) {
        self.reachProgress = min(max(reachProgress, 0.0), 1.0)
        self.iconSize = iconSize
        self.inkColor = inkColor
    }

    public var body: some View {
        let p = reachProgress
        let strokeW = max(1.5, iconSize * 0.15)
        ZStack {
            // Head
            Circle()
                .fill(inkColor)
                .frame(width: iconSize * 0.24, height: iconSize * 0.24)
                .offset(y: -iconSize * 0.23)

            // Torso + upward reaching arms
            StretchReachArmsShape(reach: p)
                .stroke(inkColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round))
        }
        .frame(width: iconSize, height: iconSize)
    }
}

private struct StretchReachArmsShape: Shape {
    var reach: CGFloat
    var animatableData: CGFloat {
        get { reach }
        set { reach = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + nx * w, y: rect.minY + ny * h)
        }
        let handY = 0.56 - (0.44 * reach)   // sweeps from shoulder level (0.56) -> overhead reach (0.12)
        let handSpread = 0.28 + (0.04 * (1.0 - reach))

        var path = Path()
        // Spine / torso
        path.move(to: pt(0.50, 0.44))
        path.addLine(to: pt(0.50, 0.86))
        // Left arm reaching up
        path.move(to: pt(0.50, 0.50))
        path.addLine(to: pt(0.50 - handSpread, handY))
        // Right arm reaching up
        path.move(to: pt(0.50, 0.50))
        path.addLine(to: pt(0.50 + handSpread, handY))
        return path
    }
}
