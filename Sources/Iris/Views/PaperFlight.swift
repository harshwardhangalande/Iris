import SwiftUI

/// Vector artwork in the Now panel's fixed 332 × 132 point content area.
/// The wing opens once. Timer updates alone advance the marker.
struct PaperFlight: View, Animatable {
    private typealias Ink = IrisDesign.Flight
    let appearance: IrisDesign.Appearance
    let active: Bool
    var progress: CGFloat

    var unfold: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, unfold) }
        set { (progress, unfold) = (newValue.first, newValue.second) }
    }

    static let start = CGPoint(x: 4, y: 126)
    static let end = CGPoint(x: 320, y: 76)
    static let route = Path { path in
        path.move(to: start)
        path.addCurve(to: CGPoint(x: 159, y: 120), control1: CGPoint(x: 79, y: 115),
                      control2: CGPoint(x: 96, y: 136))
        path.addCurve(to: CGPoint(x: 198, y: 90), control1: CGPoint(x: 218, y: 98),
                      control2: CGPoint(x: 211, y: 87))
        path.addCurve(to: end, control1: CGPoint(x: 173, y: 94),
                      control2: CGPoint(x: 205, y: 157))
    }

    static func trail(_ progress: CGFloat) -> (path: Path, point: CGPoint) {
        guard progress > 0 else { return (Path(), start) }
        guard progress < 1 else { return (route, end) }
        let path = route.trimmedPath(from: 0, to: progress)
        return (path, path.cgPath.currentPoint)
    }

    var body: some View {
        Canvas { context, _ in
            context.artworkLight(in: CGRect(x: 158, y: 0, width: 174, height: 120), appearance: appearance)
            context.stroke(Self.route, with: .color(appearance.flightGuide), style: Ink.dotted)
            if active {
                let trail = Self.trail(progress)
                let gradient = GraphicsContext.Shading.linearGradient(
                    appearance.flightGradient, startPoint: Self.start, endPoint: Self.end)
                context.stroke(trail.path, with: gradient, style: Ink.solid)
                let dot = CGRect(origin: trail.point, size: .zero)
                    .insetBy(dx: -Ink.marker, dy: -Ink.marker)
                context.fill(Path(ellipseIn: dot), with: .color(appearance.flightTip))
            }
            Self.sparkles.forEach { context.fill($0, with: .color(appearance.flightTip)) }
            // The bird settles into one pose in Reduce Motion. Time stays visible on the path.
            let phase = appearance.reduceMotion ? CGFloat(0.5) : progress
            context.translateBy(x: 180 - 10 * phase, y: 4 + 6 * (1 - phase))
            context.rotate(by: .degrees(4 - 6 * Double(phase)))
            context.scaleBy(x: 0.94, y: 0.94)
            Self.drawCrane(in: &context, unfold: unfold)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let sparkles = [(162, 63, 4), (247, 7, 4), (296, 79, 5), (167, 44, 2), (312, 64, 2)]
        .map { (x: CGFloat, y: CGFloat, radius: CGFloat) in
            Path { path in
                path.move(to: CGPoint(x: x, y: y - radius))
                for (dx, dy) in [(0.8, 0.0), (0.0, 1.0), (-0.8, 0.0), (0.0, -1.0)] {
                    path.addQuadCurve(to: CGPoint(x: x + radius * dx, y: y + radius * dy),
                                      control: CGPoint(x: x, y: y))
                }
            }
        }

    // Each polygon is one fold of the paper, ordered from the far wing to the near wing.
    static func drawCrane(in context: inout GraphicsContext, unfold: CGFloat) {
        func fold(_ ink: [Color], _ points: (CGFloat, CGFloat)...) {
            var path = Path()
            path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
            let box = path.boundingRect
            context.fill(path, with: .linearGradient(Gradient(colors: ink), startPoint: box.origin,
                                                    endPoint: CGPoint(x: box.maxX, y: box.maxY)))
        }
        // Keep the paper creases joined as each tip rotates out of the folded pose.
        let angle = (1 - unfold) * CGFloat.pi / 3
        let near = (70 - 59 * cos(angle) + 25 * sin(angle), 63 + 16 * sin(angle) - 63 * cos(angle))
        let far = (88 + 15 * cos(angle) - 45 * sin(angle), 60 - 15 * sin(angle) - 45 * cos(angle))
        fold(Ink.violet, (66, 71), far, (99, 70), (65, 93))
        fold(Ink.lilac, (79, 72), far, (91, 70))
        fold(Ink.tail, (83, 62), (164, 23), (101, 85), (68, 93))
        fold(Ink.peach, (164, 23), (81, 78), (88, 60))
        fold(Ink.shadow, (81, 78), (116, 55), (99, 84), (70, 93))
        fold(Ink.lilac, (26, 36), (80, 77), (71, 93))
        fold(Ink.violet, (26, 36), (54, 65), (71, 93))
        fold(Ink.cream, (0, 52), (26, 36), (36, 49), (24, 46))
        fold(Ink.lilac, (46, 63), (97, 66), (66, 97), (44, 83))
        fold(Ink.body, (68, 96), (103, 66), near)
        fold(Ink.cream, near, (70, 63), (103, 66))
        fold(Ink.wing, near, (70, 63), (68, 96))
        fold(Ink.crease, (70, 63), (68, 96), (80, 65))
    }
}
