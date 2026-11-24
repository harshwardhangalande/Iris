import SwiftUI
import AppKit

// MARK: - Playful Design System Tokens (Duolingo Style)
public enum PlayfulColor {
    // 1. Vibrant Action Accents
    public static let mintGreen = Color(red: 0.14, green: 0.82, blue: 0.56)
    public static let mintGreenBevel = Color(red: 0.08, green: 0.64, blue: 0.42)

    public static let sunflower = Color(red: 1.00, green: 0.77, blue: 0.18)
    public static let sunflowerBevel = Color(red: 0.86, green: 0.60, blue: 0.10)

    public static let coral = Color(red: 1.00, green: 0.36, blue: 0.38)
    public static let coralBevel = Color(red: 0.84, green: 0.24, blue: 0.26)

    public static let skyBlue = Color(red: 0.22, green: 0.72, blue: 1.00)
    public static let skyBlueBevel = Color(red: 0.12, green: 0.54, blue: 0.84)

    public static let grape = Color(red: 0.64, green: 0.36, blue: 0.98)
    public static let grapeBevel = Color(red: 0.48, green: 0.22, blue: 0.82)

    // 2. Playful Neutral Tones
    public static let slateBase = Color(red: 0.22, green: 0.24, blue: 0.28)
    public static let slateBevel = Color(red: 0.15, green: 0.16, blue: 0.20)
    public static let slateText = Color(red: 0.18, green: 0.20, blue: 0.25)

    public static let chalkBase = Color(red: 0.96, green: 0.97, blue: 0.98)
    public static let chalkBevel = Color(red: 0.84, green: 0.86, blue: 0.89)

    // 3. Adaptive Surface Colors
    public static func cardBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.14, green: 0.15, blue: 0.18).opacity(0.92)
            : Color(red: 0.98, green: 0.98, blue: 1.00).opacity(0.95)
    }

    public static func cardBorder(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.14)
            : Color.black.opacity(0.08)
    }

    public static func cardBottomBevel(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.black.opacity(0.45)
            : Color.black.opacity(0.12)
    }
}

public enum PlayfulRadius {
    public static let small: CGFloat = 12
    public static let medium: CGFloat = 18
    public static let large: CGFloat = 26
    public static let card: CGFloat = 28
    public static let pill: CGFloat = 999
}

// MARK: - Playful Card ViewModifier
public struct PlayfulCardModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    let cornerRadius: CGFloat
    let bevelDepth: CGFloat

    public init(cornerRadius: CGFloat = PlayfulRadius.card, bevelDepth: CGFloat = 4) {
        self.cornerRadius = cornerRadius
        self.bevelDepth = bevelDepth
    }

    public var body: some View {
        EmptyView()
    }

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(PlayfulColor.cardBackground(for: colorScheme))
            )
            .overlay(
                // Chunky 3D Bottom Bevel Layer
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(PlayfulColor.cardBottomBevel(for: colorScheme), lineWidth: bevelDepth)
                    .offset(y: bevelDepth / 2)
                    .mask(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            )
            .overlay(
                // Surrounding Crispy Border
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(PlayfulColor.cardBorder(for: colorScheme), lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 16, x: 0, y: 8)
    }
}

public extension View {
    func playfulCard(cornerRadius: CGFloat = PlayfulRadius.card, bevelDepth: CGFloat = 4) -> some View {
        self.modifier(PlayfulCardModifier(cornerRadius: cornerRadius, bevelDepth: bevelDepth))
    }
}
