import SwiftUI

/// A still landscape. All coordinates share the same view box, including the lake reflection.
struct HorizonView: View, Equatable {
    let theme: IrisColorTheme
    let dark: Bool

    private func ink(_ rgb: Int) -> Color {
        Color(red: Double((rgb >> 16) & 255) / 255,
              green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255)
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 364, y: size.height / 206)
            let sky = CGRect(x: 0, y: 0, width: 364, height: 206)
            let indigo = theme == .indigoApricot
            let matcha = theme == .playfulMatcha
            let summit = indigo ? 0x9286bc : (matcha ? 0x89ae89 : 0x74b7b0)
            let middle = indigo ? 0x454c80 : (matcha ? 0x3f7158 : 0x266162)
            let near = indigo ? 0x2b315b : (matcha ? 0x234837 : 0x133d42)
            let shore = ink(indigo ? 0x131832 : (matcha ? 0x0f271e : 0x0c242b))
            let skyTop = dark ? (indigo ? 0x171b3b : 0x102832) : (indigo ? 0xe3e6ff : 0xd4ebe9)
            let skyMiddle = dark ? (indigo ? 0x514378 : 0x1b525c) : (indigo ? 0xadbff4 : 0x93d7d1)
            let sun = CGPoint(x: 264, y: 94)
            context.fill(Path(sky), with: .linearGradient(
                Gradient(colors: [ink(skyTop), ink(skyMiddle), ink(0xffcf99)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: 158)))
            context.fill(Path(sky), with: .radialGradient(
                Gradient(colors: [ink(0xffbf72).opacity(0.86), ink(0xffce92).opacity(0.20), .clear]),
                center: sun, startRadius: 12, endRadius: 90))
            if dark {
                for (x, y, r) in [(179.0, 51.0, 0.8), (193, 73, 1), (232, 46, 0.7), (292, 55, 1),
                                   (338, 65, 0.8), (310, 43, 0.6), (217, 62, 0.45), (258, 59, 0.55)] {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.7)))
                }
            }
            for radius in [36.0, 28.0, 20.0] {
                let rect = CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ink(0xffefbd).opacity(radius == 20 ? 1 : 0.13)))
            }
            for (x, y, span) in [(210.0, 87.0, 4.0), (220, 80, 5), (229, 89, 3)] {
                var bird = Path()
                bird.move(to: CGPoint(x: x - span, y: y - 1))
                bird.addQuadCurve(to: CGPoint(x: x, y: y + 1.5), control: CGPoint(x: x - 1.4, y: y - 1))
                bird.addQuadCurve(to: CGPoint(x: x + span, y: y - 2), control: CGPoint(x: x + 1.3, y: y - 1.6))
                context.stroke(bird, with: .color(shore), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
            }

            func ridge(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: points[0].0, y: 206))
                for (x, y) in points { path.addLine(to: CGPoint(x: x, y: y)) }
                path.addLine(to: CGPoint(x: points.last!.0, y: 206))
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            ridge([(76, 137), (175, 87), (186, 91), (201, 101), (209, 100), (234, 115), (250, 106),
                   (258, 110), (278, 99), (284, 101), (313, 80), (322, 84), (337, 78), (364, 85)], ink(summit))
            ridge([(180, 150), (202, 120), (237, 126), (269, 111), (288, 108), (319, 93), (329, 95), (364, 73)], ink(middle).opacity(0.73))
            ridge([(0, 86), (128, 80), (164, 99), (182, 103), (218, 125), (245, 131), (266, 142)], ink(middle))
            ridge([(255, 148), (304, 123), (322, 122), (342, 109), (364, 105)], ink(near))
            let lake = CGRect(x: 0, y: 142, width: 364, height: 64)
            context.fill(Path(lake), with: .linearGradient(
                Gradient(colors: [ink(summit), ink(middle), ink(near)]),
                startPoint: CGPoint(x: 0, y: 142), endPoint: CGPoint(x: 0, y: 200)))
            for row in 0..<23 {
                let t = Double(row)
                let width = 4 + (1 + sin(t * 2.1)) * (4 + t * 0.2)
                let x = sun.x + sin(t * 5) * (2 + t * 0.33) - width / 2
                let y = 143 + t * 1.6 + t * t * 0.036
                context.fill(Path(roundedRect: CGRect(x: x, y: y, width: width, height: 1.2), cornerRadius: 0.6),
                             with: .color(ink(0xffedb3).opacity(0.85 - t * 0.028)))
            }

            func forest(start: Double, end: Double, base: Double, slope: Double, height: Double, color: Color) {
                var trees = Path()
                for x in stride(from: start, to: end, by: 2.6) {
                    let ground = base + (x - start) * slope
                    let h = height * (0.63 + sin(x * 35.4) * 0.22 + cos(x * 0.79) * 0.15)
                    for level in 0..<4 {
                        let y = ground - h + Double(level) * h * 0.19
                        let w = h * (0.07 + Double(level) * 0.034)
                        trees.move(to: CGPoint(x: x, y: y))
                        trees.addLine(to: CGPoint(x: x + w, y: y + h * 0.46))
                        trees.addLine(to: CGPoint(x: x - w, y: y + h * 0.46))
                        trees.closeSubpath()
                    }
                }
                context.fill(trees, with: .color(color))
            }
            ridge([(0, 91), (154, 127), (220, 149), (248, 153), (0, 172)], ink(near))
            forest(start: 140, end: 224, base: 124, slope: 0.34, height: 15, color: ink(near))
            ridge([(364, 170), (286, 155), (312, 146), (364, 122)], shore)
            forest(start: 301, end: 367, base: 151, slope: -0.43, height: 24, color: shore)
            forest(start: 343, end: 368, base: 142, slope: -0.39, height: 62, color: shore)
            ridge([(0, 123), (145, 152), (209, 168), (232, 182), (279, 194), (323, 181), (364, 153)], shore)
            forest(start: 142, end: 207, base: 157, slope: 0.26, height: 27, color: shore)
            forest(start: 316, end: 372, base: 190, slope: -0.69, height: 35, color: shore)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
