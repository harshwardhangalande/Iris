import SwiftUI

// MARK: - Unified Thick-Rounded-Stroke Reminder Shapes (Consistent Across Pills, Orbs & Settings Previews)

/// Tightly framed thick-rounded chevron eyes (`> <`) for small pill and parked-orb icon slots.
public struct CompactChevronEyesShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height)
        guard s > 0 else { return Path() }
        let midX = rect.midX
        let midY = rect.midY
        let halfHeight = s * 0.23
        let innerApexOffset = s * 0.14
        let armReachX = s * 0.26

        var path = Path()
        // Left eye (`>`)
        path.move(to: CGPoint(x: midX - innerApexOffset - armReachX, y: midY - halfHeight))
        path.addLine(to: CGPoint(x: midX - innerApexOffset, y: midY))
        path.addLine(to: CGPoint(x: midX - innerApexOffset - armReachX, y: midY + halfHeight))

        // Right eye (`<`)
        path.move(to: CGPoint(x: midX + innerApexOffset + armReachX, y: midY - halfHeight))
        path.addLine(to: CGPoint(x: midX + innerApexOffset, y: midY))
        path.addLine(to: CGPoint(x: midX + innerApexOffset + armReachX, y: midY + halfHeight))
        return path
    }
}

/// Outlined water droplet shape built for unified thick-rounded-stroke rendering.
public struct WaterDropStrokeShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height)
        guard s > 0 else { return Path() }
        let originX = rect.midX - s * 0.5
        let originY = rect.midY - s * 0.5
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: originX + nx * s, y: originY + ny * s)
        }

        var path = Path()
        path.move(to: pt(0.50, 0.11))
        path.addCurve(to: pt(0.84, 0.61), control1: pt(0.62, 0.28), control2: pt(0.84, 0.44))
        path.addCurve(to: pt(0.50, 0.89), control1: pt(0.84, 0.78), control2: pt(0.69, 0.89))
        path.addCurve(to: pt(0.16, 0.61), control1: pt(0.31, 0.89), control2: pt(0.16, 0.78))
        path.addCurve(to: pt(0.50, 0.11), control1: pt(0.16, 0.44), control2: pt(0.38, 0.28))
        path.closeSubpath()
        return path
    }
}

// MARK: - Unified Reminder Icon View (Pills, Parked Orbs & Static Previews)

public struct WellnessReminderGlyphView: View {
    let kind: String
    let size: CGFloat
    let tintColor: Color

    public init(kind: String, size: CGFloat, tintColor: Color) {
        self.kind = kind
        self.size = size
        self.tintColor = tintColor
    }

    public static func roundedStrokeWidth(for size: CGFloat) -> CGFloat {
        max(1.5, size * 0.135)
    }

    public var body: some View {
        let strokeW = Self.roundedStrokeWidth(for: size)
        let strokeStyle = StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round)

        Group {
            switch kind {
            case "blink":
                CompactChevronEyesShape()
                    .stroke(tintColor, style: strokeStyle)
                    .frame(width: size, height: size)

            case "water":
                ZStack {
                    WaterDropStrokeShape()
                        .fill(tintColor.opacity(0.22))
                    WaterDropStrokeShape()
                        .stroke(tintColor, style: strokeStyle)
                }
                .frame(width: size, height: size)

            case "posture":
                MorphablePostureArrowShape(morphProgress: 1.0)
                    .stroke(tintColor, style: strokeStyle)
                    .frame(width: size, height: size)

            case "breath":
                ZStack {
                    Circle()
                        .stroke(tintColor.opacity(0.42), style: strokeStyle)
                        .frame(width: size * 0.84, height: size * 0.84)
                    Circle()
                        .stroke(tintColor, style: strokeStyle)
                        .frame(width: size * 0.42, height: size * 0.42)
                }
                .frame(width: size, height: size)

            case "stretch":
                StretchReachOrbIconView(
                    reachProgress: 0.88,
                    iconSize: size,
                    inkColor: tintColor
                )

            default:
                Image(systemName: WellnessPopupCategorySpec.forKind(kind).actionSymbol)
                    .font(.system(size: size * 0.82, weight: .semibold))
                    .foregroundColor(tintColor)
                    .frame(width: size, height: size)
            }
        }
    }
}

// MARK: - Deterministic Eye Blink & Gentle Glance Kinematics (Preserved Test Compatibility)
public struct OrbEyeFrameState: Equatable, Sendable {
    public let openness: CGFloat
    public let glanceOffsetX: CGFloat
    public let glanceOffsetY: CGFloat

    public init(openness: CGFloat, glanceOffsetX: CGFloat, glanceOffsetY: CGFloat) {
        self.openness = openness
        self.glanceOffsetX = glanceOffsetX
        self.glanceOffsetY = glanceOffsetY
    }
}

public enum OrbBlinkKinematics {
    public static let cycleDuration: TimeInterval = 3.42

    public static func sample(elapsedSeconds: TimeInterval) -> OrbEyeFrameState {
        let safeElapsed = max(0, elapsedSeconds)
        let cycleIndex = Int(floor(safeElapsed / cycleDuration))
        let t = safeElapsed.truncatingRemainder(dividingBy: cycleDuration)

        let openness: CGFloat
        switch t {
        case 0.00..<0.10:
            let p = CGFloat(t / 0.10)
            openness = 1.0 - (0.84 * easeInQuad(p))
        case 0.10..<0.25:
            let p = CGFloat((t - 0.10) / 0.15)
            openness = 0.16 + (0.84 * easeOutQuad(p))
        case 0.25..<0.37:
            openness = 1.0
        case 0.37..<0.47:
            let p = CGFloat((t - 0.37) / 0.10)
            openness = 1.0 - (0.84 * easeInQuad(p))
        case 0.47..<0.62:
            let p = CGFloat((t - 0.47) / 0.15)
            openness = 0.16 + (0.84 * easeOutQuad(p))
        default:
            openness = 1.0
        }

        var glanceX: CGFloat = 0
        if cycleIndex % 2 == 1, t >= 1.25, t <= 2.15 {
            let local = (t - 1.25) / 0.90
            let bell = CGFloat(sin(local * .pi))
            let direction: CGFloat = (cycleIndex % 4 == 1) ? 1.0 : -1.0
            glanceX = 1.65 * bell * direction
        }

        return OrbEyeFrameState(openness: openness, glanceOffsetX: glanceX, glanceOffsetY: 0)
    }

    private static func easeInQuad(_ x: CGFloat) -> CGFloat {
        let clamped = min(max(x, 0), 1)
        return clamped * clamped
    }

    private static func easeOutQuad(_ x: CGFloat) -> CGFloat {
        let clamped = min(max(x, 0), 1)
        return 1.0 - (1.0 - clamped) * (1.0 - clamped)
    }
}

private final class OrbAnimatedGlyphModel: ObservableObject {
    var startDate: Date = Date()
}

// MARK: - Animated Reminder Glyph Preview (Chevron-Eye Blink Scene + Unified Thick-Rounded Strokes)
public struct OrbAnimatedGlyphView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let kind: String
    let size: CGFloat
    let tintColor: Color
    let pupilCutoutColor: Color
    let isActive: Bool
    let isHovered: Bool
    let hoverPointerNormalized: CGSize

    @StateObject private var model = OrbAnimatedGlyphModel()

    public init(
        kind: String,
        size: CGFloat = 18,
        tintColor: Color = .white,
        pupilCutoutColor: Color = Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 1.0),
        isActive: Bool = true,
        isHovered: Bool = false,
        hoverPointerNormalized: CGSize = .zero
    ) {
        self.kind = kind
        self.size = size
        self.tintColor = tintColor
        self.pupilCutoutColor = pupilCutoutColor
        self.isActive = isActive
        self.isHovered = isHovered
        self.hoverPointerNormalized = hoverPointerNormalized
    }

    public var body: some View {
        Group {
            if !isActive || reduceMotion {
                staticGlyphView
                    .animation(.easeInOut(duration: 0.20), value: kind)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive || reduceMotion)) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(model.startDate))
                    animatedGlyphView(elapsed: elapsed)
                }
            }
        }
        .onAppear {
            model.startDate = Date()
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var staticGlyphView: some View {
        if kind == "blink" {
            // Static / Reduce Motion: show crisp chevron eyes from blink spec with thick rounded strokes
            BlinkOrbIconView(
                eyeState: .restingChevrons,
                orbDiameter: size * 1.48,
                inkColor: tintColor,
                reduceMotion: false
            )
            .frame(width: size, height: size)
        } else {
            WellnessReminderGlyphView(kind: kind, size: size, tintColor: tintColor)
        }
    }

    @ViewBuilder
    private func animatedGlyphView(elapsed: TimeInterval) -> some View {
        let strokeW = WellnessReminderGlyphView.roundedStrokeWidth(for: size)
        let strokeStyle = StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round)

        switch kind {
        case "blink":
            // Loops smoothly through open chevrons -> squash -> blink twice -> happy arcs -> calm hold
            let cycle = 3.55
            let local = elapsed.truncatingRemainder(dividingBy: cycle)
            let sceneTime = 0.55 + local
            let eyeState = BlinkOrbKinematics.sample(at: sceneTime)
            let fadeTail = local > 3.25 ? max(0.0, 1.0 - (local - 3.25) / 0.30) : (local < 0.14 ? (local / 0.14) : 1.0)
            BlinkOrbIconView(
                eyeState: eyeState,
                orbDiameter: size * 1.48,
                inkColor: tintColor,
                reduceMotion: false
            )
            .opacity(0.25 + 0.75 * fadeTail)
            .frame(width: size, height: size)

        case "water":
            let fillPhase = 0.45 + 0.42 * ((sin(elapsed * 2.2) + 1.0) * 0.5)
            let angle = sin(elapsed * 2.2) * 5.0
            ZStack {
                WaterDropStrokeShape()
                    .fill(tintColor.opacity(0.88))
                    .mask(
                        GeometryReader { geo in
                            let h = geo.size.height * fillPhase
                            Rectangle()
                                .frame(width: geo.size.width, height: h)
                                .position(x: geo.size.width * 0.5, y: geo.size.height - h * 0.5)
                        }
                    )
                WaterDropStrokeShape()
                    .stroke(tintColor, style: strokeStyle)
            }
            .rotationEffect(.degrees(angle), anchor: .bottom)
            .frame(width: size, height: size)

        case "posture":
            let wave = (sin(elapsed * 2.1 - .pi * 0.5) + 1.0) * 0.5
            let morph = 0.52 + 0.48 * wave
            MorphablePostureArrowShape(morphProgress: morph)
                .stroke(tintColor, style: strokeStyle)
                .offset(y: -wave * size * 0.05)
                .frame(width: size, height: size)

        case "breath":
            let wave = (sin(elapsed * 1.8) + 1.0) * 0.5 // ~3.5s inhale/exhale cycle
            ZStack {
                Circle()
                    .stroke(tintColor.opacity(0.36 + 0.34 * (1.0 - wave)), style: strokeStyle)
                    .frame(width: size * (0.64 + 0.28 * wave), height: size * (0.64 + 0.28 * wave))
                Circle()
                    .stroke(tintColor, style: strokeStyle)
                    .frame(width: size * (0.28 + 0.16 * wave), height: size * (0.28 + 0.16 * wave))
            }
            .frame(width: size, height: size)

        case "stretch":
            let reach = 0.35 + 0.65 * ((sin(elapsed * 2.1 - .pi * 0.5) + 1.0) * 0.5)
            StretchReachOrbIconView(
                reachProgress: reach,
                iconSize: size,
                inkColor: tintColor
            )

        default:
            WellnessReminderGlyphView(kind: kind, size: size, tintColor: tintColor)
        }
    }
}
