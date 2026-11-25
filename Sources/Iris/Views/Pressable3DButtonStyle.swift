import SwiftUI
import AppKit

public enum Pressable3DVariant {
    case primary
    case secondary
    case destructive
    case warning
    case sky
    case custom(fill: Color, bevel: Color, foreground: Color)

    func colors(for colorScheme: ColorScheme) -> (fill: Color, bevel: Color, text: Color) {
        switch self {
        case .primary:
            return (PlayfulColor.mintGreen, PlayfulColor.mintGreenBevel, .white)
        case .secondary:
            if colorScheme == .dark {
                return (PlayfulColor.slateBase, PlayfulColor.slateBevel, .white)
            } else {
                return (PlayfulColor.chalkBase, PlayfulColor.chalkBevel, Color(red: 0.18, green: 0.20, blue: 0.24))
            }
        case .destructive:
            return (PlayfulColor.coral, PlayfulColor.coralBevel, .white)
        case .warning:
            return (PlayfulColor.sunflower, PlayfulColor.sunflowerBevel, Color(red: 0.20, green: 0.15, blue: 0.05))
        case .sky:
            return (PlayfulColor.skyBlue, PlayfulColor.skyBlueBevel, .white)
        case .custom(let fill, let bevel, let text):
            return (fill, bevel, text)
        }
    }
}

public struct Pressable3DButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var variant: Pressable3DVariant
    var cornerRadius: CGFloat
    var depth: CGFloat
    var horizontalPadding: CGFloat
    var verticalPadding: CGFloat

    public init(
        variant: Pressable3DVariant = .primary,
        cornerRadius: CGFloat = PlayfulRadius.medium,
        depth: CGFloat = 3.5,
        horizontalPadding: CGFloat = 18,
        verticalPadding: CGFloat = 11
    ) {
        self.variant = variant
        self.cornerRadius = cornerRadius
        self.depth = depth
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
    }

    public func makeBody(configuration: Configuration) -> some View {
        let colors = variant.colors(for: colorScheme)
        let isPressed = configuration.isPressed
        let isPrimaryHero: Bool
        if case .primary = variant {
            isPrimaryHero = true
        } else {
            isPrimaryHero = false
        }

        return configuration.label
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundColor(colors.text)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .offset(y: (isPressed && !reduceMotion) ? depth : 0)
            .background(
                ZStack {
                    // 1. Bottom 3D Bevel Slab (Static foundation)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(colors.bevel)
                        .offset(y: depth)

                    // 2. Front Top Face (Depresses on click)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(colors.fill)
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(isPrimaryHero ? 0.36 : 0.16),
                                            Color.white.opacity(isPrimaryHero ? 0.08 : 0.04)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.0
                                )
                        )
                        .offset(y: (isPressed && !reduceMotion) ? depth : 0)
                }
            )
            .opacity(isPressed && reduceMotion ? 0.75 : 1.0)
            .animation(reduceMotion ? .easeInOut(duration: 0.1) : .spring(response: 0.18, dampingFraction: 0.62), value: isPressed)
            .onChange(of: isPressed) { pressed in
                if pressed {
                    HapticFeedbackService.shared.buttonTap()
                }
            }
    }
}

@MainActor
public extension Button {
    func pressable3D(
        variant: Pressable3DVariant = .primary,
        cornerRadius: CGFloat = PlayfulRadius.medium,
        depth: CGFloat = 3.5,
        horizontalPadding: CGFloat = 18,
        verticalPadding: CGFloat = 11
    ) -> some View {
        self.buttonStyle(
            Pressable3DButtonStyle(
                variant: variant,
                cornerRadius: cornerRadius,
                depth: depth,
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding
            )
        )
    }
}
