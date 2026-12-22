import SwiftUI

/// All placements share the same folded crane as the Now panel.
struct FlightTrail: View {
    typealias Style = IrisDesign.Approach
    let style: BreakApproach
    let reading: FlightReading
    var reduced = false
    var contrast = false

    var body: some View {
        Canvas { context, size in
            let edge = style == .edge || style == .adaptive
            let bead = style == .adaptive
            let inset = bead ? Style.bead : IrisDesign.Space.compact
            let span = max(0, size.width - 2 * inset)
            let y = edge ? size.height - Style.pathWidth / 2 : size.height * 0.65
            let bow = edge || reduced ? 0 : Style.curve
            let start = CGPoint(x: inset, y: y)
            var path = Path()
            path.move(to: start)
            path.addCurve(to: CGPoint(x: inset + span, y: y),
                          control1: CGPoint(x: inset + span / 3, y: y - bow * 3),
                          control2: CGPoint(x: inset + span * 2 / 3, y: y + bow))
            let progress = reading.progress
            let filled = path.trimmedPath(from: 0, to: progress)
            let point = progress > 0 ? filled.cgPath.currentPoint : start
            let border = contrast ? Style.guardWidth * 2 : Style.guardWidth
            if !bead {
                context.stroke(path, with: .color(Style.ink), style: Style.guide)
                context.stroke(path, with: .color(IrisDesign.PaperAndBloom.champagne), style: Style.dots)
            }
            if progress > 0 {
                context.stroke(filled, with: .color(Style.ink), lineWidth: Style.pathWidth + 2 * border)
                context.stroke(filled, with: .linearGradient(Gradient(colors: Style.colors),
                                                             startPoint: start, endPoint: point),
                               lineWidth: Style.pathWidth)
            }
            if bead {
                if reading.duration - reading.remaining >= min(10, reading.duration / 3) {
                    let center = CGPoint(x: point.x, y: size.height - Style.bead - border)
                    let circle = Path(ellipseIn: CGRect(origin: center, size: .zero)
                        .insetBy(dx: -Style.bead, dy: -Style.bead))
                    context.stroke(circle, with: .color(Style.ink), lineWidth: border * 2)
                    context.fill(circle, with: .color(IrisDesign.PaperAndBloom.champagne))
                }
            } else {
                // Keep even the highest wing inside the bottom six points of the display.
                let bird = edge ? Style.edgeCrane : Style.crane
                let center = CGPoint(x: point.x, y: edge ? size.height - bird.height / 2 : size.height / 2)
                Self.crane(&context, at: center, size: bird, time: reduced ? nil : reading.remaining)
            }
        }
        .accessibilityHidden(true)
    }

    static func crane(_ context: inout GraphicsContext, at point: CGPoint, size: CGSize, time: Double?) {
        let unfold = time.map { 0.86 + 0.14 * cos($0 * .pi) } ?? 1
        context.translateBy(x: point.x + size.width / 2, y: point.y - size.height / 2)
        context.scaleBy(x: -size.width / 164, y: size.height / 97)
        PaperFlight.drawCrane(in: &context, unfold: unfold)
    }
}

struct ApproachView: View {
    typealias Style = IrisDesign.Approach
    let style: BreakApproach
    let reading: FlightReading
    let theme: IrisColorTheme
    var cursor = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let appearance = IrisDesign.Appearance(dark: scheme == .dark, theme: theme,
            increasedContrast: contrast == .increased, reduceTransparency: reduceTransparency,
            reduceMotion: reduceMotion)
        return content(appearance)
    }

    func content(_ appearance: IrisDesign.Appearance) -> some View {
        let trail = FlightTrail(style: style, reading: reading, reduced: appearance.reduceMotion,
                                contrast: appearance.increasedContrast)
        return Group {
            if cursor || style == .capsule {
                HStack(spacing: IrisDesign.Space.small) {
                    if cursor || !reading.expanded {
                        Canvas { ctx, size in
                            FlightTrail.crane(&ctx, at: CGPoint(x: size.width / 2, y: size.height / 2),
                                size: size, time: !appearance.reduceMotion && reading.seconds <= 5 ? reading.remaining : nil)
                        }
                        .frame(width: IrisDesign.Space.large, height: IrisDesign.Space.regular)
                        .accessibilityHidden(true)
                    } else {
                        trail.frame(width: Style.trail.width, height: Style.trail.height)
                    }
                    if cursor || reading.expanded {
                        Text("Break in \(reading.seconds)s")
                            .font(IrisDesign.Typography.action.monospacedDigit())
                            .foregroundStyle(appearance.primary)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, IrisDesign.Space.compact)
                .frame(height: cursor ? Style.cursor.height : Style.capsule.height)
                .modifier(IrisDesign.Glass(shape: Capsule(), role: .panel, appearance: appearance))
                .animation(appearance.motion(IrisDesign.Motion.transition), value: reading.expanded)
            } else {
                trail
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.announcement)
        .allowsHitTesting(false)
    }
}
