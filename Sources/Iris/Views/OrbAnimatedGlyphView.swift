import SwiftUI

// MARK: - Deterministic Eye Blink & Gentle Glance Kinematics (Testable Pure Functions)
public struct OrbEyeFrameState: Equatable, Sendable {
    public let openness: CGFloat       // 0.14 (closed slit) ... 1.0 (open round eye)
    public let glanceOffsetX: CGFloat  // -1.6 ... +1.6 horizontal gaze drift
    public let glanceOffsetY: CGFloat

    public init(openness: CGFloat, glanceOffsetX: CGFloat, glanceOffsetY: CGFloat) {
        self.openness = openness
        self.glanceOffsetX = glanceOffsetX
        self.glanceOffsetY = glanceOffsetY
    }
}

public enum OrbBlinkKinematics {
    public static let cycleDuration: TimeInterval = 3.42

    /// Double-blink timeline (~0.10s close, ~0.15s open, brief gap, second blink, 2.8s calm rest)
    /// with an occasional gentle lateral glance during alternate rest windows.
    public static func sample(elapsedSeconds: TimeInterval) -> OrbEyeFrameState {
        let safeElapsed = max(0, elapsedSeconds)
        let cycleIndex = Int(floor(safeElapsed / cycleDuration))
        let t = safeElapsed.truncatingRemainder(dividingBy: cycleDuration)

        let openness: CGFloat
        switch t {
        case 0.00..<0.10:
            // First close (0.10s)
            let p = CGFloat(t / 0.10)
            openness = 1.0 - (0.84 * easeInQuad(p))
        case 0.10..<0.25:
            // First open (0.15s)
            let p = CGFloat((t - 0.10) / 0.15)
            openness = 0.16 + (0.84 * easeOutQuad(p))
        case 0.25..<0.37:
            // Gap between double blinks (0.12s)
            openness = 1.0
        case 0.37..<0.47:
            // Second close (0.10s)
            let p = CGFloat((t - 0.37) / 0.10)
            openness = 1.0 - (0.84 * easeInQuad(p))
        case 0.47..<0.62:
            // Second open (0.15s)
            let p = CGFloat((t - 0.47) / 0.15)
            openness = 0.16 + (0.84 * easeOutQuad(p))
        default:
            openness = 1.0
        }

        // Occasional gentle glance every 2nd cycle between 1.25s and 2.15s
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

// MARK: - Code-Drawn Animated Reminder Glyph (Canvas Double-Blinking Eyes & Tasteful Idle Icon Motion)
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
                    let elapsed = timeline.date.timeIntervalSince(model.startDate)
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
            eyeCanvas(state: OrbEyeFrameState(openness: 1.0, glanceOffsetX: 0, glanceOffsetY: 0))
        } else {
            Image(systemName: WellnessPopupCategorySpec.forKind(kind).actionSymbol)
                .font(.system(size: size * 0.78, weight: .semibold))
                .foregroundColor(tintColor)
                .frame(width: size, height: size)
        }
    }

    @ViewBuilder
    private func animatedGlyphView(elapsed: TimeInterval) -> some View {
        switch kind {
        case "blink":
            let frame = OrbBlinkKinematics.sample(elapsedSeconds: elapsed)
            eyeCanvas(state: frame)

        case "water":
            // Gentle droplet wobble + buoyant vertical bob
            let angle = sin(elapsed * 2.5) * 6.5
            let bob = cos(elapsed * 2.5) * (size * 0.055)
            Image(systemName: "drop.fill")
                .font(.system(size: size * 0.78, weight: .semibold))
                .foregroundColor(tintColor)
                .rotationEffect(.degrees(angle), anchor: .bottom)
                .offset(y: bob)
                .frame(width: size, height: size)

        case "breath":
            // Expanding/contracting calm concentric halo + center breath bead
            let wave = (sin(elapsed * 1.8) + 1.0) * 0.5 // 0...1 (~3.5s cycle)
            ZStack {
                Circle()
                    .stroke(tintColor.opacity(0.32 + 0.30 * (1.0 - wave)), lineWidth: max(1.1, size * 0.08))
                    .frame(width: size * (0.58 + 0.34 * wave), height: size * (0.58 + 0.34 * wave))
                Circle()
                    .fill(tintColor)
                    .frame(width: size * (0.34 + 0.14 * wave), height: size * (0.34 + 0.14 * wave))
            }
            .frame(width: size, height: size)

        case "posture":
            // Subtle tall-spine vertical poise lift
            let lift = -max(0, sin(elapsed * 1.9)) * (size * 0.08)
            Image(systemName: "figure.walk")
                .font(.system(size: size * 0.76, weight: .semibold))
                .foregroundColor(tintColor)
                .offset(y: lift)
                .frame(width: size, height: size)

        case "stretch":
            // Gentle overhead stretch breathe & tilt
            let expand = 0.94 + 0.10 * ((sin(elapsed * 2.1) + 1.0) * 0.5)
            let sway = sin(elapsed * 2.1) * 4.0
            Image(systemName: "figure.arms.open")
                .font(.system(size: size * 0.76, weight: .semibold))
                .foregroundColor(tintColor)
                .scaleEffect(expand)
                .rotationEffect(.degrees(sway))
                .frame(width: size, height: size)

        default:
            Image(systemName: WellnessPopupCategorySpec.forKind(kind).actionSymbol)
                .font(.system(size: size * 0.78, weight: .semibold))
                .foregroundColor(tintColor)
                .frame(width: size, height: size)
        }
    }

    private func eyeCanvas(state: OrbEyeFrameState) -> some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let eyeDiameter = min(w * 0.36, h * 0.44)
            let spacing = eyeDiameter * 0.42
            let centerY = h * 0.5
            let leftCenterX = (w * 0.5) - (eyeDiameter * 0.5 + spacing * 0.5)
            let rightCenterX = (w * 0.5) + (eyeDiameter * 0.5 + spacing * 0.5)

            let openHeight = eyeDiameter * max(0.16, state.openness)
            let eyeCenters = [
                CGPoint(x: leftCenterX, y: centerY),
                CGPoint(x: rightCenterX, y: centerY)
            ]

            let lookX: CGFloat
            let lookY: CGFloat
            if isHovered {
                lookX = min(max(hoverPointerNormalized.width, -1), 1) * (eyeDiameter * 0.20)
                lookY = min(max(hoverPointerNormalized.height, -1), 1) * (eyeDiameter * 0.16)
            } else {
                lookX = state.glanceOffsetX * (eyeDiameter / 8.0)
                lookY = state.glanceOffsetY * (eyeDiameter / 8.0)
            }

            for center in eyeCenters {
                let eyeRect = CGRect(
                    x: center.x - eyeDiameter * 0.5,
                    y: center.y - openHeight * 0.5,
                    width: eyeDiameter,
                    height: openHeight
                )
                context.fill(Path(ellipseIn: eyeRect), with: .color(tintColor))

                if state.openness > 0.55 {
                    let pupilSize = eyeDiameter * 0.36
                    let pupilRect = CGRect(
                        x: center.x + lookX - pupilSize * 0.5,
                        y: center.y + lookY - pupilSize * 0.5,
                        width: pupilSize,
                        height: pupilSize
                    )
                    context.fill(Path(ellipseIn: pupilRect), with: .color(pupilCutoutColor))
                }
            }
        }
        .frame(width: size * 1.18, height: size)
    }
}
