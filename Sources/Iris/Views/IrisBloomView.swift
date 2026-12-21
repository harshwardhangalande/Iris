import SwiftUI
import ImageIO

/// Only a display snapshot. Completed habits beyond the daily goal stay in history.
struct BloomStage: Equatable {
    static let goal = 8
    let day: String
    let count: Int

    init(_ stats: DailyStats) {
        day = stats.dateString
        count = min(Self.goal, max(0, stats.wellnessCompleted))
    }

    func start(after previous: Self, today: Bool, reduceMotion: Bool) -> Int {
        guard today, !reduceMotion, previous.day == day else { return count }
        return min(previous.count, count)
    }
}

/// Unpublished memory outlives the daily view without observing the timer.
final class BloomMemory: ObservableObject {
    var last: BloomStage
    init(_ stats: DailyStats) { last = BloomStage(stats) }
}

struct IrisBloomView: View {
    let stage: BloomStage
    let today: Bool
    let appearance: IrisDesign.Appearance
    let bloomMemory: BloomMemory
    private final class Playback: ObservableObject {
        @Published var progress: Double?
    }
    @StateObject private var playback = Playback()

    var body: some View {
        let start = stage.start(after: bloomMemory.last, today: today, reduceMotion: appearance.reduceMotion)
        BloomDrawing(progress: playback.progress ?? Double(start), appearance: appearance)
            .equatable()
            .onAppear { update(to: stage) }
            .onChange(of: stage) { newStage in update(to: newStage) }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    // The macOS 13 onChange closure may capture the preceding view value.
    // Use the delivered stage for both the animation target and the next starting point.
    private func update(to target: BloomStage) {
        let start = target.start(after: bloomMemory.last, today: today, reduceMotion: appearance.reduceMotion)
        let animation = start < target.count ? IrisDesign.Motion.bloom(from: start, to: target.count) : nil
        withAnimation(animation) { playback.progress = Double(target.count) }
        if today { bloomMemory.last = target }
    }
}

/// Transparent Moonlit layers exported from the original vector illustration.
/// Decode once, independently of screen scale and of SwiftUI's animation frames.
enum BloomPart: String, CaseIterable {
    case leaf1, leaf2, leaf3, leaf4, leaf5, leaf6, leaf7, leaf8, leaf9
    case leaf10, leaf11, leaf12, leaf13, leaf14, leaf15, leaf16, leaf17, leaf18
    case stems, left, right, crown, west, east, lip, heart, dew, star, pollen

    private static let images: [Self: Image] = {
        var images = [Self: Image]()
        for part in allCases {
            guard let url = Bundle.module.url(forResource: part.rawValue, withExtension: "png", subdirectory: "Resources/Bloom"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            images[part] = Image(decorative: part.litArtwork(image), scale: 1)
        }
        return images
    }()

    var image: Image? { Self.images[self] }

    // Apply light in each petal's own coordinates once. The highlights then
    // travel with the hinges, including when a side flower is mirrored.
    private func litArtwork(_ image: CGImage) -> CGImage {
        let intensity: CGFloat
        switch self {
        case .crown, .left, .right: intensity = 1
        case .west, .east: intensity = 0.48
        default: return image
        }
        let colors = IrisDesign.PaperAndBloom.petalLight.compactMap(\.cgColor)
        guard colors.count == IrisDesign.PaperAndBloom.petalLight.count,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil),
              let ctx = CGContext(data: nil, width: image.width, height: image.height,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        ctx.draw(image, in: rect)
        ctx.setBlendMode(.sourceAtop)
        ctx.setAlpha(intensity)
        ctx.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.maxY),
                               end: CGPoint(x: rect.midX, y: rect.height * 0.2), options: [])
        return ctx.makeImage() ?? image
    }
}

/// Each interval between two integers is one completed habit.
struct MoonlitTime {
    let progress: Double

    func phase(_ step: Int, delay: Double = 0, span: Double = 0.83) -> Double {
        let t = min(1, max(0, (progress - Double(step - 1) - delay) / span))
        return t * t * (3 - 2 * t)
    }

    func swing(_ step: Int, delay: Double = 0) -> Double {
        let t = (progress - Double(step - 1) - delay) / (0.96 - delay)
        guard t > 0, t < 1 else { return 0 }
        return sin(2 * .pi * t) * sin(.pi * t)
    }

    var sway: Double { swing(Int(progress) + 1) }
}

private struct BloomDrawing: View, Animatable, Equatable {
    var progress: Double
    let appearance: IrisDesign.Appearance
    private var time: MoonlitTime { MoonlitTime(progress: progress) }

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.progress == rhs.progress && lhs.appearance.dark == rhs.appearance.dark &&
        lhs.appearance.opaque == rhs.appearance.opaque
    }

    var body: some View {
        Canvas { context, size in
            // Preserve the Affinity artboard proportions and crop unused margins.
            let scale = min(size.width / 1280, size.height / 836)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -640, y: -425)
            context.artworkLight(in: CGRect(x: 0, y: 8, width: 1280, height: 810),
                                 appearance: appearance, strength: 0.46 + 0.54 * progress / Double(BloomStage.goal))
            drawFoliage(context)
            flower(context, step: 6, x: 178, y: 463, turn: -23, width: 0.35, height: 0.329)
            flower(context, step: 7, x: 1104, y: 428, turn: 22, width: 0.351, height: 0.344)
            flower(context, step: 2, x: 644, y: 358, turn: -3, width: 1, height: 1)
            dew(context, step: 8, index: 3, x: 367, y: 681, scale: 1.06)
            dew(context, step: 8, index: 4, x: 388, y: 686, scale: 0.45)
            dew(context, step: 8, index: 5, x: 887, y: 665, scale: 0.94)
            dew(context, step: 8, index: 6, x: 903, y: 657, scale: 0.44)
            starlight(context)
        }
    }

    private struct Blade {
        let part: BloomPart
        let x, y, angle, pivotX, pivotY: Double
    }

    private static let blades: [Blade] = [
        Blade(part: .leaf1, x: 638, y: 803, angle: -27.28, pivotX: 101, pivotY: 545),
        Blade(part: .leaf2, x: 643, y: 805, angle: 19.88, pivotX: 3, pivotY: 568),
        Blade(part: .leaf3, x: 639, y: 795, angle: -22.13, pivotX: 23, pivotY: 298),
        Blade(part: .leaf4, x: 638, y: 798, angle: 20.99, pivotX: 27, pivotY: 344),
        Blade(part: .leaf5, x: 640, y: 803, angle: -68.28, pivotX: 6, pivotY: 555),
        Blade(part: .leaf6, x: 639, y: 804, angle: 65.82, pivotX: 35, pivotY: 584),
        Blade(part: .leaf7, x: 639, y: 803, angle: -43.97, pivotX: 14, pivotY: 436),
        Blade(part: .leaf8, x: 641, y: 805, angle: 47.11, pivotX: 58, pivotY: 427),
        Blade(part: .leaf9, x: 639, y: 805, angle: -35.74, pivotX: 47, pivotY: 329),
        Blade(part: .leaf10, x: 641, y: 804, angle: 32.65, pivotX: 21, pivotY: 354),
        Blade(part: .leaf11, x: 638, y: 803, angle: -78.11, pivotX: 3, pivotY: 528),
        Blade(part: .leaf12, x: 643, y: 804, angle: 71.7, pivotX: 103, pivotY: 529),
        Blade(part: .leaf13, x: 642, y: 805, angle: -65.37, pivotX: 42, pivotY: 440),
        Blade(part: .leaf14, x: 638, y: 804, angle: 64.81, pivotX: 10, pivotY: 412),
        Blade(part: .leaf15, x: 642, y: 805, angle: -44.52, pivotX: 16, pivotY: 257),
        Blade(part: .leaf16, x: 644, y: 804, angle: 32.28, pivotX: 53, pivotY: 273),
        Blade(part: .leaf17, x: 641, y: 804, angle: -15.67, pivotX: 31, pivotY: 148),
        Blade(part: .leaf18, x: 642, y: 804, angle: 22.49, pivotX: 18, pivotY: 173)
    ]

    private func drawFoliage(_ context: GraphicsContext) {
        for (i, blade) in Self.blades.enumerated() {
            if i == 4 { context.part(.stems, -162, -342) }
            let lift = time.phase(1, delay: Double(i % 6) * 0.042, span: 0.72)
            let turn = (i.isMultiple(of: 2) ? 1.0 : -1.0) * (13 * (1 - lift) + time.sway * 0.92)
            context.part(blade.part, blade.pivotX, blade.pivotY, x: blade.x, y: blade.y,
                         angle: blade.angle + turn, scaleX: 0.74 + 0.26 * lift, scaleY: 0.71 + 0.29 * lift)
        }
    }

    // The central flower opens over four habits. Each side flower uses the
    // same hinges with its entire sequence compressed into one habit.
    private func flower(_ source: GraphicsContext, step: Int, x: Double, y: Double,
                        turn: Double, width: Double, height: Double) {
        let main = step == 2
        let crownStep = main ? 3 : step
        let wingStep = main ? 4 : step
        let bud = time.phase(step, span: main ? 0.8 : 0.35)
        let crown = time.phase(crownStep, delay: 0.06, span: main ? 0.78 : 0.6)
        let throat = time.phase(wingStep, delay: 0.18, span: 0.61)
        let lip = time.phase(main ? 5 : step, delay: 0.32, span: 0.62)
        let lift = (main ? 0.47 + 0.49 * bud : 0.38 + 0.58 * bud) + 0.04 * time.phase(8)
        var ctx = source
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: .degrees(turn))
        ctx.scaleBy(x: width, y: height)
        if !main { ctx.rotate(by: .degrees((step == 6 ? -3 : 3) * time.swing(step))) }
        ctx.scaleBy(x: lift, y: lift * (1 + 0.018 * time.sway))

        for left in [true, false] {
            let spread = time.phase(crownStep, delay: left ? 0.04 : 0.16, span: 0.72)
            let twist = (left ? 1.0 : -1.0) * (36 * (1 - spread) + 3 * time.swing(crownStep, delay: 0.1))
            let length = left ? (step == 6 ? 0.8 : 0.89) : (step == 7 ? 0.78 : 0.86)
            ctx.part(left ? .left : .right, 116, 305, x: left ? -4 : 6, y: left ? 0 : 1,
                     angle: left ? -40 : 39, baseX: left ? 1 : 0.94, baseY: length, twist: twist,
                     scaleX: 0.19 + 0.81 * spread, scaleY: 0.62 + 0.38 * spread, alpha: 0.51 + 0.49 * bud)
        }
        ctx.part(.crown, 116, 305, y: 1, angle: -5, baseX: 1.01, baseY: 1.02, twist: 3 * (1 - crown),
                 scaleX: 0.28 + 0.38 * bud + 0.34 * crown, scaleY: 0.62 + 0.24 * bud + 0.14 * crown)
        for west in [true, false] {
            let spread = time.phase(wingStep, delay: west ? 0.03 : 0.17, span: 0.72)
            ctx.part(west ? .west : .east, 3, 105, angle: west ? -5 : 3,
                     baseX: west ? -0.912 : 0.91, baseY: west ? 0.97 : 0.98, twist: -56 * (1 - spread),
                     scaleX: 0.15 + 0.85 * spread, scaleY: 0.14 + 0.86 * spread, alpha: min(1, spread * 4))
        }
        ctx.part(.lip, 157, 9, y: -3, angle: 2, scaleX: 0.12 + 0.88 * lip,
                 scaleY: 0.05 + 0.95 * lip, alpha: min(1, lip * 4))
        ctx.part(.heart, 74, 67, scaleX: 0.55 + 0.45 * throat, scaleY: 0.55 + 0.45 * throat, alpha: throat)
        if main {
            dew(ctx, step: 5, index: 0, x: -80, y: 129, scale: 1.08)
            dew(ctx, step: 5, index: 1, x: -97, y: 114, scale: 0.45)
            dew(ctx, step: 5, index: 2, x: 213, y: -47, scale: 0.6)
        }
    }

    private func dew(_ ctx: GraphicsContext, step: Int, index: Int, x: Double, y: Double, scale: Double) {
        let t = time.phase(step, delay: 0.56 + 0.08 * Double(index % 3), span: 0.26)
        let radius = scale * t * (1 + 0.22 * sin(.pi * t))
        ctx.part(.dew, 14, 13, x: x, y: y, angle: -28, scaleX: radius, scaleY: radius, alpha: t)
    }

    private func starlight(_ ctx: GraphicsContext) {
        let finish = time.phase(8)
        guard finish > 0 else { return }
        ctx.part(.pollen, -237, -76, alpha: finish)
        let stars = [(266.0, 201.0, 23.0), (947, 137, 30), (1060, 222, 12)]
        for (i, star) in stars.enumerated() {
            let t = time.phase(8, delay: 0.17 + 0.14 * Double(i), span: 0.53)
            let size = star.2 * (t + 0.5 * sin(.pi * t)) / 30
            ctx.part(.star, 120, 120, x: star.0, y: star.1, angle: 7 + 25 * (t - 1),
                     scaleX: size, scaleY: size, alpha: finish)
        }
    }
}

private extension GraphicsContext {
    /// Apply the artwork transform before rotating each petal at its hinge.
    func part(_ item: BloomPart, _ pivotX: Double, _ pivotY: Double, x: Double = 0, y: Double = 0,
              angle: Double = 0, baseX: Double = 1, baseY: Double = 1, twist: Double = 0,
              scaleX: Double = 1, scaleY: Double = 1, alpha: Double = 1) {
        guard alpha > 0, scaleX != 0, let image = item.image else { return }
        var layer = self
        layer.opacity *= alpha
        layer.translateBy(x: x, y: y)
        layer.rotate(by: .degrees(angle))
        layer.scaleBy(x: baseX, y: baseY)
        layer.rotate(by: .degrees(twist))
        layer.scaleBy(x: scaleX, y: scaleY)
        layer.draw(image, at: CGPoint(x: -pivotX, y: -pivotY), anchor: .topLeading)
    }
}
