import SwiftUI

// MARK: - Tactical Textures for Iris "Split the Screen" Break Style

/// Deterministic random generator so tactile textures remain stable without flickering on redraws
struct SeededRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64 = 0xDEADBEEFCAFE) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

public struct LeatherTextureView: View {
    let colorName: String

    private var baseColor: Color {
        switch colorName.lowercased() {
        case "black":
            return Color(red: 0.12, green: 0.12, blue: 0.13)
        case "blue":
            return Color(red: 0.12, green: 0.20, blue: 0.32)
        default: // "tan"
            return Color(red: 0.62, green: 0.38, blue: 0.18)
        }
    }

    private var stitchColor: Color {
        switch colorName.lowercased() {
        case "black":
            return Color(white: 0.35)
        case "blue":
            return Color(red: 0.35, green: 0.50, blue: 0.70)
        default:
            return Color(red: 0.82, green: 0.65, blue: 0.45)
        }
    }

    public init(colorName: String = "tan") {
        self.colorName = colorName
    }

    public var body: some View {
        ZStack {
            // Base Leather Surface with Natural Color Grading
            baseColor

            // Grain Gradient Overlay
            RadialGradient(
                gradient: Gradient(colors: [
                    Color.white.opacity(0.12),
                    Color.clear,
                    Color.black.opacity(0.35)
                ]),
                center: .center,
                startRadius: 100,
                endRadius: 600
            )

            // Tactile Leather Micro-Pores and Grain Pattern
            Canvas { context, size in
                var rng = SeededRandomNumberGenerator(seed: 98765)
                for _ in 0..<1800 {
                    let x = CGFloat.random(in: 0...size.width, using: &rng)
                    let y = CGFloat.random(in: 0...size.height, using: &rng)
                    let radius = CGFloat.random(in: 0.8...2.2, using: &rng)
                    let poreRect = CGRect(x: x, y: y, width: radius, height: radius)
                    
                    // Dark pore indentation
                    context.fill(Path(ellipseIn: poreRect), with: .color(Color.black.opacity(0.18)))
                    
                    // Specular highlight on pore rim
                    let highlightRect = CGRect(x: x + 0.6, y: y + 0.6, width: radius * 0.7, height: radius * 0.7)
                    context.fill(Path(ellipseIn: highlightRect), with: .color(Color.white.opacity(0.08)))
                }
            }

            // Surrounding Hand-Stitched Leather Seam Border
            GeometryReader { geo in
                let inset: CGFloat = 24
                let rect = geo.frame(in: .local).insetBy(dx: inset, dy: inset)

                // Indented Seam Trench
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.black.opacity(0.4), lineWidth: 2)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)

                // Stitches
                RoundedRectangle(cornerRadius: 16)
                    .stroke(stitchColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 7]))
                    .frame(width: rect.width, height: rect.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }
}

public struct LinenTextureView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.16, green: 0.17, blue: 0.20)

            // Cross-Hatch Fabric Grid Canvas
            Canvas { context, size in
                let spacing: CGFloat = 4.0
                
                // Horizontal warp threads
                var y: CGFloat = 0
                while y < size.height {
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(p, with: .color(Color.white.opacity(0.04)), lineWidth: 1.2)
                    y += spacing
                }

                // Vertical weft threads
                var x: CGFloat = 0
                while x < size.width {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(p, with: .color(Color.white.opacity(0.04)), lineWidth: 1.2)
                    x += spacing
                }
            }

            // Vignette shading
            RadialGradient(
                gradient: Gradient(colors: [Color.clear, Color.black.opacity(0.45)]),
                center: .center,
                startRadius: 200,
                endRadius: 700
            )
        }
    }
}

public struct CuttingMatTextureView: View {
    let colorName: String

    private var baseColor: Color {
        switch colorName.lowercased() {
        case "gray":
            return Color(red: 0.18, green: 0.20, blue: 0.22)
        case "purple":
            return Color(red: 0.25, green: 0.16, blue: 0.32)
        default: // "green"
            return Color(red: 0.10, green: 0.26, blue: 0.22)
        }
    }

    public init(colorName: String = "green") {
        self.colorName = colorName
    }

    public var body: some View {
        ZStack {
            baseColor

            // Architect Precision Grid Canvas
            Canvas { context, size in
                let majorSpacing: CGFloat = 50.0
                let minorSpacing: CGFloat = 10.0

                // Minor Grid Lines
                var y: CGFloat = 0
                while y < size.height {
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(p, with: .color(Color.white.opacity(0.08)), lineWidth: 0.5)
                    y += minorSpacing
                }

                var x: CGFloat = 0
                while x < size.width {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(p, with: .color(Color.white.opacity(0.08)), lineWidth: 0.5)
                    x += minorSpacing
                }

                // Major Grid Lines with Ruler Markings
                y = 0
                var rowIndex = 0
                while y < size.height {
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(p, with: .color(Color.white.opacity(0.25)), lineWidth: 1.0)

                    let text = Text("\(rowIndex * 5)")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.35))
                    context.draw(text, at: CGPoint(x: 18, y: y - 6))

                    y += majorSpacing
                    rowIndex += 1
                }

                x = 0
                var colIndex = 0
                while x < size.width {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(p, with: .color(Color.white.opacity(0.25)), lineWidth: 1.0)

                    let text = Text("\(colIndex * 5)")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.35))
                    context.draw(text, at: CGPoint(x: x + 6, y: 16))

                    x += majorSpacing
                    colIndex += 1
                }

                // 45-degree and 60-degree Angle Guidelines
                var diag1 = Path()
                diag1.move(to: CGPoint(x: 0, y: size.height))
                diag1.addLine(to: CGPoint(x: size.width, y: size.height - size.width))
                context.stroke(diag1, with: .color(Color.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))

                var diag2 = Path()
                diag2.move(to: CGPoint(x: 0, y: size.height / 2))
                diag2.addLine(to: CGPoint(x: size.width, y: size.height / 2 - (size.width * 0.577)))
                context.stroke(diag2, with: .color(Color.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
            }

            // Subtle surface wear
            LinearGradient(
                colors: [Color.white.opacity(0.04), Color.clear, Color.black.opacity(0.2)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

public struct BrushedMetalTextureView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.14, green: 0.15, blue: 0.16)

            // Fine vertical brushed hairline scratches
            Canvas { context, size in
                var rng = SeededRandomNumberGenerator(seed: 54321)
                for _ in 0..<2400 {
                    let x = CGFloat.random(in: 0...size.width, using: &rng)
                    let y = CGFloat.random(in: 0...size.height, using: &rng)
                    let len = CGFloat.random(in: 30...140, using: &rng)

                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x, y: min(size.height, y + len)))

                    let isBright = Bool.random(using: &rng)
                    let color = isBright ? Color.white.opacity(0.04) : Color.black.opacity(0.06)
                    context.stroke(p, with: .color(color), lineWidth: 0.8)
                }
            }

            // Anisotropic Linear Metallic Specular Reflection
            LinearGradient(
                colors: [
                    Color.white.opacity(0.08),
                    Color.clear,
                    Color.white.opacity(0.18),
                    Color.clear,
                    Color.white.opacity(0.06)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}

// Unified Resolver
public struct TacticalTextureCanvas: View {
    let texture: String
    let colorName: String

    public init(texture: String, colorName: String = "tan") {
        self.texture = texture
        self.colorName = colorName
    }

    public var body: some View {
        switch texture.lowercased() {
        case "linen":
            LinenTextureView()
        case "cuttingmat":
            CuttingMatTextureView(colorName: colorName)
        case "brushedmetal":
            BrushedMetalTextureView()
        default: // "leather"
            LeatherTextureView(colorName: colorName)
        }
    }
}
