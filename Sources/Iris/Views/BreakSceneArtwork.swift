import SwiftUI
import ImageIO

/// Cache immutable background plates, not rendered animation frames.
private enum ScenePlates {
    static let cache = NSCache<NSString, CGImage>()
    static func image(_ scene: BreakScene) -> Image? {
        let key = scene.rawValue as NSString
        if let cached = cache.object(forKey: key) { return Image(decorative: cached, scale: 1) }
        guard let url = scene.artwork,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        cache.setObject(image, forKey: key)
        return Image(decorative: image, scale: 1)
    }
}

struct BreakSceneArtwork: View {
    private typealias Design = IrisDesign.Scene
    let scene: BreakScene
    let progress: CGFloat
    let animate: Bool
    var thumbnail = false
    private final class Entrance: ObservableObject { @Published var arrived = false }
    @StateObject private var entry = Entrance()

    var body: some View {
        GeometryReader { geo in
            let ratio = Design.width / Design.height
            let height = geo.size.height
            let width = geo.size.width
            let artWidth = thumbnail ? height * ratio : min(width, height * ratio)
            let artHeight = artWidth / ratio
            let extra = width - artWidth
            let extraTop = height - artHeight
            let plate = ScenePlates.image(scene)?.resizable().interpolation(.high)
            HStack(spacing: IrisDesign.Space.zero) {
                if extra > 0 {
                    // Extend the quiet left edge across wide displays and the Settings banner.
                    plate
                        .frame(width: max(artWidth, extra * 4), height: height)
                        .frame(width: extra, alignment: .leading)
                        .clipped().scaleEffect(x: -1, y: 1)
                }
                VStack(spacing: IrisDesign.Space.zero) {
                    if extraTop > 0 {
                        // Preserve the moon and crane proportions on narrower displays.
                        plate
                            .frame(width: artWidth, height: max(artHeight, extraTop * 8))
                            .frame(height: extraTop, alignment: .top)
                            .clipped().scaleEffect(x: 1, y: -1)
                    }
                    ZStack {
                        if let plate {
                            plate
                        } else {
                            scene == .daylight ? Design.paper : Design.night
                        }
                        FlightIllustration(scene: scene, progress: progress, entrance: !animate || entry.arrived ? 1 : 0)
                            .animation(animate ? Design.travel : nil, value: progress)
                            .onAppear {
                                if animate { withAnimation(Design.arrival) { entry.arrived = true } }
                            }
                    }
                    .frame(width: artWidth, height: artHeight)
                }
            }
            .offset(x: thumbnail ? width * 0.5 - artWidth * 0.75 : 0)
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct FlightIllustration: View, Animatable {
    private typealias Ink = IrisDesign.Scene
    let scene: BreakScene
    var progress: CGFloat
    var entrance: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(progress, entrance) }
        set { (progress, entrance) = (newValue.first, newValue.second) }
    }

    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / Ink.width, y: size.height / Ink.height)
            let p = min(1, max(0, progress))
            let lift = (1 - entrance) * 54
            var origin = CGPoint(x: 1020, y: 252 - lift)
            var scale: CGFloat = 2.5
            switch scene {
            case .flight, .daylight:
                trail(ctx, p)
                for star in [(986.0,417.0), (1220,265), (1374,455)] {
                    sparkle(ctx, at: CGPoint(x: star.0, y: star.1))
                }
            case .water:
                water(ctx, p)
            case .petal:
                origin = CGPoint(x: 1070, y: 237 - lift)
                scale = 1.55
                petals(ctx, p)
            case .lunar:
                origin = CGPoint(x: 861, y: 397 - lift)
                scale = 1.9
                orbit(ctx, p)
            case .dynamic: return
            }
            if scene == .daylight {
                ctx.addFilter(.shadow(color: Ink.shadow, radius: 15, x: 10, y: 20))
            }
            ctx.translateBy(x: origin.x, y: origin.y)
            ctx.scaleBy(x: scale, y: scale)
            PaperFlight.drawCrane(in: &ctx, unfold: 0.42 + entrance * 0.58)
        }
    }

    private func trail(_ source: GraphicsContext, _ p: CGFloat) {
        var ctx = source
        ctx.translateBy(x: 886, y: 344)
        ctx.scaleBy(x: 1.82, y: 2.13)
        let color = scene == .daylight ? Ink.violet : Ink.orchid
        ctx.stroke(PaperFlight.route, with: .color(color.opacity(0.56)), style: IrisDesign.Flight.dotted)
        let line = PaperFlight.trail(p)
        let shading = GraphicsContext.Shading.linearGradient(Ink.trail, startPoint: PaperFlight.start, endPoint: PaperFlight.end)
        ctx.stroke(line.path, with: scene == .daylight ? .color(color) : shading, style: IrisDesign.Flight.solid)
        bead(ctx, line.point, radius: 4.5)
    }

    private func water(_ source: GraphicsContext, _ p: CGFloat) {
        var reflection = source
        reflection.opacity = 0.42 * entrance
        reflection.translateBy(x: 1020, y: 686)
        reflection.scaleBy(x: 2.5, y: -1.9)
        reflection.addFilter(.blur(radius: 2.4))
        PaperFlight.drawCrane(in: &reflection, unfold: 0.42 + entrance * 0.58)
        var ctx = source
        ctx.translateBy(x: 1192, y: 495)
        for i in 0..<4 {
            let r = CGFloat(i) * 56 + 150 + 30 * entrance
            ctx.stroke(Path(ellipseIn: CGRect(x: -r, y: -r * 0.15, width: 2 * r, height: r * 0.3)),
                       with: .color(Ink.mint.opacity(0.25 - Double(i) * 0.05)), lineWidth: 1.8)
        }
        let arc = Path { path in
            path.move(to: CGPoint(x: -272, y: 0))
            path.addCurve(to: CGPoint(x: 272, y: 0), control1: CGPoint(x: -272, y: 76),
                          control2: CGPoint(x: 272, y: 76))
        }
        ctx.stroke(arc, with: .color(Ink.mint.opacity(0.28)), lineWidth: 3)
        let lit = arc.trimmedPath(from: 0, to: p)
        ctx.stroke(lit, with: .color(Ink.mint), lineWidth: 4)
        bead(ctx, p == 0 ? CGPoint(x: -272, y: 0) : lit.cgPath.currentPoint)
    }

    private func petals(_ source: GraphicsContext, _ p: CGFloat) {
        let petal = Path { path in
            path.move(to: .zero)
            path.addCurve(to: CGPoint(x: 88, y: -15), control1: CGPoint(x: 29, y: -53), control2: CGPoint(x: 49, y: -7))
            path.addCurve(to: .zero, control1: CGPoint(x: 62, y: 15), control2: CGPoint(x: 31, y: 7))
        }
        for i in 0..<5 {
            var ctx = source
            let t = CGFloat(i) / 5
            let phase = min(1, max(0, p * 5 - CGFloat(i)))
            ctx.translateBy(x: 840 + 318 * t, y: 615 - 245 * t - phase * 16)
            ctx.rotate(by: .degrees(28 - Double(i) * 14))
            ctx.scaleBy(x: 1 - t * 0.7, y: 1 - t * 0.7)
            ctx.opacity = 0.47 + phase * 0.53
            ctx.fill(petal, with: .linearGradient(Ink.fold, startPoint: CGPoint(x: 0, y: -32),
                                                 endPoint: CGPoint(x: 60, y: 10)))
            ctx.stroke(petal, with: .color(Ink.gold.opacity(0.72)), lineWidth: 1.4)
        }
        sparkle(source, at: CGPoint(x: 1196, y: 238))
        sparkle(source, at: CGPoint(x: 1001, y: 444))
    }

    private func orbit(_ source: GraphicsContext, _ p: CGFloat) {
        var ctx = source
        ctx.translateBy(x: 1186, y: 482)
        ctx.rotate(by: .degrees(-20))
        // Keep the rear arc behind the moon. Only the near arc carries time.
        let ellipse = Path(ellipseIn: CGRect(x: -340, y: -88, width: 680, height: 176))
        ctx.stroke(ellipse.trimmedPath(from: 0, to: 0.58), with: .color(Ink.gold.opacity(0.64)), lineWidth: 1.6)
        ctx.stroke(ellipse.trimmedPath(from: 0.92, to: 1), with: .color(Ink.gold.opacity(0.64)), lineWidth: 1.6)
        let angle = CGFloat.pi * (1 - p)
        bead(ctx, CGPoint(x: 340 * cos(angle), y: 88 * sin(angle)))
    }

    private func bead(_ ctx: GraphicsContext, _ point: CGPoint, radius: CGFloat = 9) {
        let dot = CGRect(origin: point, size: .zero).insetBy(dx: -radius, dy: -radius)
        ctx.fill(Path(ellipseIn: dot), with: .linearGradient(Gradient(colors: [Ink.speck, Ink.gold, Ink.amber]),
                                                           startPoint: dot.origin, endPoint: CGPoint(x: dot.maxX, y: dot.maxY)))
    }

    private func sparkle(_ ctx: GraphicsContext, at point: CGPoint) {
        let star = Path { path in
            path.move(to: CGPoint(x: point.x, y: point.y - 10))
            for offset in [(8.0,0.0), (0,10), (-8,0), (0,-10)] {
                path.addQuadCurve(to: CGPoint(x: point.x + offset.0, y: point.y + offset.1), control: point)
            }
        }
        ctx.fill(star, with: .color(scene == .daylight ? Ink.amber : Ink.gold))
    }
}
