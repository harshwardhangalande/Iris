import SwiftUI

// MARK: - Pluggable Orb Icon Scene Identifier
public enum OrbIconSceneKind: String, CaseIterable, Equatable, Sendable {
    case posture
    case blink
    case water
    case breath
    case stretch

    public static func from(kind: String) -> OrbIconSceneKind {
        OrbIconSceneKind(rawValue: kind.lowercased()) ?? .blink
    }
}

// MARK: - Pure Per-Frame State for Blink Signature Eye Scene
public struct BlinkOrbEyeState: Equatable, Sendable {
    public let openness: CGFloat            // 1.0 = > < open chevrons, 0.0 = - - closed flat bars
    public let arcBlend: CGFloat            // 0.0 = chevron phase, 1.0 = happy arcs ◠ ◠
    public let squashScaleX: CGFloat        // 1.08 during 0.70s pop-peak squash
    public let squashScaleY: CGFloat        // ~0.72 dip at 0.70s -> ~1.06 rebound -> 1.0
    public let chevronOpacity: Double
    public let chevronTiltDegrees: Double   // Subtle tilt during 1.35..1.45s dissolve
    public let chevronScale: CGFloat
    public let arcOpacity: Double
    public let arcBobOffsetFactor: CGFloat  // Relative to d (-0.03d upward peak around 1.43s -> 0)
    public let arcScale: CGFloat

    public static let restingChevrons = BlinkOrbEyeState(
        openness: 1.0,
        arcBlend: 0.0,
        squashScaleX: 1.0,
        squashScaleY: 1.0,
        chevronOpacity: 1.0,
        chevronTiltDegrees: 0.0,
        chevronScale: 1.0,
        arcOpacity: 0.0,
        arcBobOffsetFactor: 0.0,
        arcScale: 1.0
    )

    public static let restingHappyArcs = BlinkOrbEyeState(
        openness: 1.0,
        arcBlend: 1.0,
        squashScaleX: 1.0,
        squashScaleY: 1.0,
        chevronOpacity: 0.0,
        chevronTiltDegrees: 0.0,
        chevronScale: 1.0,
        arcOpacity: 1.0,
        arcBobOffsetFactor: 0.0,
        arcScale: 1.0
    )
}

// MARK: - Deterministic Single-Clock Blink Scene Kinematics (0.50s .. 3.00s)
public enum BlinkOrbKinematics {
    /// Evaluates Blink eye openness, 0.70s pop squash, double-blink timings,
    /// and 1.35–1.47s happy-arc cross-dissolve from shared clock `t`.
    public static func sample(at t: TimeInterval, reduceMotion: Bool = false) -> BlinkOrbEyeState {
        let clampedT = max(0.0, t)
        if reduceMotion {
            return .restingHappyArcs
        }

        // 1. Pop-peak one-frame squash around t = 0.70s (~30 -> 20 -> 33 px height cue)
        var squashOpenness: Double = 1.0
        var squashScaleX: Double = 1.0
        var squashScaleY: Double = 1.0
        if clampedT >= 0.66 && clampedT <= 0.77 {
            if clampedT <= 0.70 {
                let u = smoothstep(0.66, 0.70, clampedT)
                squashOpenness = 1.0 - 0.54 * u
                squashScaleX = 1.0 + 0.08 * u
                squashScaleY = 1.0 - 0.24 * u
            } else if clampedT <= 0.735 {
                let u = smoothstep(0.70, 0.735, clampedT)
                squashOpenness = 0.46 + 0.54 * u
                squashScaleX = 1.08 - 0.10 * u
                squashScaleY = 0.76 + 0.30 * u // Slight 1.06 overshoot rebound around 0.73s
            } else {
                let u = smoothstep(0.735, 0.77, clampedT)
                squashOpenness = 1.0
                squashScaleX = 0.98 + 0.02 * u
                squashScaleY = 1.06 - 0.06 * u
            }
        }

        // 2. Blink 1 (0.80–1.07s: ~0.10s fast close, ~0.08s hold, ~0.10–0.13s open)
        //    Blink 2 (1.07–1.33s: ~0.06s fast close, ~0.08s hold, ~0.12s open)
        let blinkOpenness: Double
        if clampedT < 0.79 {
            blinkOpenness = 1.0
        } else if clampedT < 0.89 {
            let u = smoothstep(0.79, 0.89, clampedT)
            blinkOpenness = 1.0 - u
        } else if clampedT < 0.975 {
            blinkOpenness = 0.0
        } else if clampedT < 1.07 {
            let u = (clampedT - 0.975) / (1.07 - 0.975)
            blinkOpenness = easeOutPower(u, power: 1.85)
        } else if clampedT < 1.13 {
            let u = smoothstep(1.07, 1.13, clampedT)
            blinkOpenness = 1.0 - u
        } else if clampedT < 1.21 {
            blinkOpenness = 0.0
        } else if clampedT < 1.33 {
            let u = (clampedT - 1.21) / (1.33 - 1.21)
            blinkOpenness = easeOutPower(u, power: 1.55)
        } else {
            blinkOpenness = 1.0
        }

        let combinedOpenness = min(squashOpenness, blinkOpenness)

        // 3. Cross-dissolve into happy arcs (1.35–1.45s) + tiny upward settle bob (~0.03d) by 1.47s
        if clampedT < 1.35 {
            return BlinkOrbEyeState(
                openness: CGFloat(combinedOpenness),
                arcBlend: 0.0,
                squashScaleX: CGFloat(squashScaleX),
                squashScaleY: CGFloat(squashScaleY),
                chevronOpacity: 1.0,
                chevronTiltDegrees: 0.0,
                chevronScale: 1.0,
                arcOpacity: 0.0,
                arcBobOffsetFactor: 0.0,
                arcScale: 1.0
            )
        } else if clampedT < 1.48 {
            let linearBlend = min(max((clampedT - 1.35) / 0.10, 0.0), 1.0)
            let blend = linearBlend
            let arcIn = pow(linearBlend, 0.85)
            let chevOut = max(0.0, 1.0 - min(max((clampedT - 1.35) / 0.085, 0.0), 1.0))

            // Upward settle bob peaking at -0.03d around 1.425s and settling to 0 by 1.48s
            let bobEnvelope: Double
            if clampedT < 1.37 || clampedT >= 1.48 {
                bobEnvelope = 0.0
            } else {
                let b = (clampedT - 1.37) / 0.11
                bobEnvelope = sin(b * .pi)
            }

            return BlinkOrbEyeState(
                openness: CGFloat(combinedOpenness),
                arcBlend: CGFloat(blend),
                squashScaleX: 1.0,
                squashScaleY: 1.0,
                chevronOpacity: chevOut,
                chevronTiltDegrees: 18.0 * smoothstep(1.35, 1.44, clampedT),
                chevronScale: CGFloat(1.0 - 0.14 * blend),
                arcOpacity: arcIn,
                arcBobOffsetFactor: CGFloat(-0.03 * bobEnvelope),
                arcScale: CGFloat(0.86 + 0.14 * smoothstep(1.35, 1.45, clampedT))
            )
        } else {
            return .restingHappyArcs
        }
    }

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        guard edge1 > edge0 else { return x >= edge1 ? 1.0 : 0.0 }
        let t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    private static func easeOutPower(_ u: Double, power: Double) -> Double {
        let t = min(max(u, 0.0), 1.0)
        return 1.0 - pow(1.0 - t, power)
    }
}

// MARK: - Animatable Blink Eyes Shape (Chevron > <  ->  Flat Bars - -  <->  Happy Arcs ◠ ◠)
public struct BlinkEyesShape: Shape {
    /// Render selector for symmetrical cross-dissolve composition while keeping `both` as default public Shape behavior.
    public enum EyeSelection: Equatable, Sendable {
        case both
        case left
        case right
    }

    /// Openness of chevron arms: 1.0 = open `> <`, 0.0 = flat horizontal bar `- -`
    public var openness: CGFloat
    /// Blend between chevron state (0.0) and downward-open smiling arcs (1.0)
    public var arcBlend: CGFloat
    private let selection: EyeSelection

    public init(openness: CGFloat, arcBlend: CGFloat, selection: EyeSelection = .both) {
        self.openness = openness
        self.arcBlend = arcBlend
        self.selection = selection
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(openness, arcBlend) }
        set {
            openness = newValue.first
            arcBlend = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        let d = min(rect.width, rect.height)
        guard d > 0 else { return Path() }

        let open = min(max(openness, 0.0), 1.0)
        let blend = min(max(arcBlend, 0.0), 1.0)
        let midX = rect.midX
        let midY = rect.midY

        // Stroke is 0.085d, so subtract ~0.085d from desired visual outer dimensions to keep ink silhouette proportional:
        // - Visual chevrons: ~0.20d wide × ~0.22d tall with ~0.14d visible gap -> apex centerline gap = 0.225d
        // - Visual flat closed bars: ~0.21d wide × 0.085d tall
        // - Visual happy arcs: ~0.29d wide × 0.16d tall
        let chevronCenterlineReachX = mix(0.125, 0.115, open) * d
        let chevronHalfHeightY = (0.072 * open) * d
        let chevronInnerApexOffsetX = 0.1125 * d

        let arcCenterlineSpanX = 0.205 * d
        let arcCenterOffsetX = 0.1925 * d
        let arcBaseOffsetY = 0.042 * d
        let arcPeakLiftY = 0.156 * d // Quad control offset so rendered curve crown sits ~0.078d above chord (+0.085d stroke ≈ 0.163d tall)

        func chevronQuad(isLeft: Bool) -> (CGPoint, CGPoint, CGPoint) {
            let sign: CGFloat = isLeft ? -1.0 : 1.0
            let outerX = midX + sign * (chevronInnerApexOffsetX + chevronCenterlineReachX)
            let innerApexX = midX + sign * chevronInnerApexOffsetX
            let topPt = CGPoint(x: outerX, y: midY - chevronHalfHeightY)
            let apexPt = CGPoint(x: innerApexX, y: midY)
            let botPt = CGPoint(x: outerX, y: midY + chevronHalfHeightY)
            return (topPt, apexPt, botPt)
        }

        func happyArcQuad(isLeft: Bool) -> (CGPoint, CGPoint, CGPoint) {
            let cx = midX + (isLeft ? -arcCenterOffsetX : arcCenterOffsetX)
            let halfSpan = arcCenterlineSpanX * 0.5
            let baseY = midY + arcBaseOffsetY
            let start = CGPoint(x: cx - halfSpan, y: baseY)
            let ctrl = CGPoint(x: cx, y: baseY - arcPeakLiftY)
            let end = CGPoint(x: cx + halfSpan, y: baseY)
            return (start, ctrl, end)
        }

        func mixPt(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: mix(a.x, b.x, t), y: mix(a.y, b.y, t))
        }

        let sides: [Bool]
        switch selection {
        case .both: sides = [true, false]
        case .left: sides = [true]
        case .right: sides = [false]
        }

        var path = Path()
        for isLeft in sides {
            let c = chevronQuad(isLeft: isLeft)
            let a = happyArcQuad(isLeft: isLeft)

            if blend <= 0.001 {
                path.move(to: c.0)
                path.addLine(to: c.1)
                path.addLine(to: c.2)
            } else if blend >= 0.999 {
                path.move(to: a.0)
                path.addQuadCurve(to: a.2, control: a.1)
            } else {
                // Smoothly morph chevron endpoints/apex to arc endpoints/control
                let p0 = mixPt(c.0, isLeft ? a.0 : a.2, blend)
                let pCtrl = mixPt(c.1, a.1, blend)
                let p2 = mixPt(c.2, isLeft ? a.2 : a.0, blend)
                path.move(to: p0)
                path.addQuadCurve(to: p2, control: pCtrl)
            }
        }
        return path
    }

    private func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }
}

// MARK: - Rendered Blink Orb Icon Scene (With Pop Squash & Symmetrical 1.35–1.47s Happy-Arc Cross-Dissolve)
public struct BlinkOrbIconView: View {
    let eyeState: BlinkOrbEyeState
    let orbDiameter: CGFloat
    let inkColor: Color
    let reduceMotion: Bool

    public init(
        eyeState: BlinkOrbEyeState,
        orbDiameter: CGFloat,
        inkColor: Color,
        reduceMotion: Bool = false
    ) {
        self.eyeState = eyeState
        self.orbDiameter = orbDiameter
        self.inkColor = inkColor
        self.reduceMotion = reduceMotion
    }

    public var body: some View {
        let strokeWidth = max(1.4, orbDiameter * 0.085)
        let strokeStyle = StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)

        ZStack {
            if reduceMotion || eyeState.arcBlend >= 0.999 {
                BlinkEyesShape(openness: 1.0, arcBlend: 1.0)
                    .stroke(inkColor, style: strokeStyle)
                    .frame(width: orbDiameter, height: orbDiameter)
                    .scaleEffect(eyeState.arcScale)
                    .offset(y: orbDiameter * eyeState.arcBobOffsetFactor)
            } else if eyeState.arcBlend <= 0.001 {
                BlinkEyesShape(openness: eyeState.openness, arcBlend: 0.0)
                    .stroke(inkColor, style: strokeStyle)
                    .frame(width: orbDiameter, height: orbDiameter)
                    .scaleEffect(x: eyeState.squashScaleX, y: eyeState.squashScaleY, anchor: .center)
            } else {
                // Symmetrical cross-dissolve matching t=1.37s and t=1.40s in blink-eye-morph.png
                if eyeState.chevronOpacity > 0.01 {
                    BlinkEyesShape(openness: eyeState.openness, arcBlend: 0.0, selection: .left)
                        .stroke(inkColor, style: strokeStyle)
                        .frame(width: orbDiameter, height: orbDiameter)
                        .rotationEffect(.degrees(-eyeState.chevronTiltDegrees), anchor: UnitPoint(x: 0.32, y: 0.5))
                        .scaleEffect(eyeState.chevronScale)
                        .opacity(eyeState.chevronOpacity)

                    BlinkEyesShape(openness: eyeState.openness, arcBlend: 0.0, selection: .right)
                        .stroke(inkColor, style: strokeStyle)
                        .frame(width: orbDiameter, height: orbDiameter)
                        .rotationEffect(.degrees(eyeState.chevronTiltDegrees), anchor: UnitPoint(x: 0.68, y: 0.5))
                        .scaleEffect(eyeState.chevronScale)
                        .opacity(eyeState.chevronOpacity)
                }

                if eyeState.arcOpacity > 0.01 {
                    BlinkEyesShape(openness: 1.0, arcBlend: 1.0)
                        .stroke(inkColor, style: strokeStyle)
                        .frame(width: orbDiameter, height: orbDiameter)
                        .scaleEffect(eyeState.arcScale)
                        .offset(y: orbDiameter * eyeState.arcBobOffsetFactor)
                        .opacity(eyeState.arcOpacity)
                }
            }
        }
        .frame(width: orbDiameter, height: orbDiameter)
    }
}
