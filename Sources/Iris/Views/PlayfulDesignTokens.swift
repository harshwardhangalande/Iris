import SwiftUI
import AppKit

// MARK: - Curated Eye-Ergonomic Color Themes
public enum IrisColorTheme: String, CaseIterable, Identifiable {
    case biophilicSage = "biophilicSage"   // Option A (Flagship Default)
    case indigoApricot = "indigoApricot"   // Option B
    case playfulMatcha = "playfulMatcha"   // Option C

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .biophilicSage: return "Biophilic Sage & Amber"
        case .indigoApricot: return "Iris Indigo & Apricot"
        case .playfulMatcha: return "Matcha & Electric Iris"
        }
    }

    public var shortTitle: String {
        switch self {
        case .biophilicSage: return "Sage & Amber"
        case .indigoApricot: return "Indigo & Apricot"
        case .playfulMatcha: return "Matcha & Iris"
        }
    }

    public var description: String {
        switch self {
        case .biophilicSage:
            return "Calming biophilic emerald (#2DB88A) and warm hearth amber (#F5A642) on low-halation graphite slate."
        case .indigoApricot:
            return "Circadian twilight indigo (#4C7BF4) paired with warm sunset apricot (#FF9666) for deep focus."
        case .playfulMatcha:
            return "High-spirit fresh matcha (#34C77B) and electric lavender-iris (#8B6BFF) contrast."
        }
    }

    public var palette: IrisThemePalette {
        switch self {
        case .biophilicSage:
            return IrisThemePalette(
                primary: Color(red: 0.176, green: 0.722, blue: 0.541),         // #2DB88A Biophilic Sage Emerald
                primaryBevel: Color(red: 0.118, green: 0.541, blue: 0.400),    // #1E8A66
                secondary: Color(red: 0.961, green: 0.651, blue: 0.259),       // #F5A642 Warm Hearth Amber
                secondaryBevel: Color(red: 0.769, green: 0.490, blue: 0.145),  // #C47D25
                softAlert: Color(red: 0.910, green: 0.435, blue: 0.408),       // #E86F68 Muted Terracotta Coral
                softAlertBevel: Color(red: 0.729, green: 0.302, blue: 0.278),
                sky: Color(red: 0.275, green: 0.659, blue: 0.878),             // #46A8E0 Soft Atmospheric Azure
                skyBevel: Color(red: 0.176, green: 0.494, blue: 0.706),
                grape: Color(red: 0.557, green: 0.431, blue: 0.910),           // #8E6EE8 Calm Twilight Violet
                grapeBevel: Color(red: 0.416, green: 0.302, blue: 0.745),
                darkSurface: Color(red: 0.094, green: 0.110, blue: 0.137),     // #181C23 Low-Halation Graphite
                darkElevated: Color(red: 0.125, green: 0.145, blue: 0.184),    // #20252F Elevated Slate
                lightSurface: Color(red: 0.969, green: 0.965, blue: 0.949),    // #F7F6F2 Warm Paper Cream
                lightElevated: Color(red: 0.992, green: 0.988, blue: 0.976),   // #FCFBF9
                darkInk: Color(red: 0.910, green: 0.929, blue: 0.949),         // #E8EDF2 Soft Off-White
                lightInk: Color(red: 0.145, green: 0.165, blue: 0.204)         // #252A34
            )

        case .indigoApricot:
            return IrisThemePalette(
                primary: Color(red: 0.298, green: 0.482, blue: 0.957),         // #4C7BF4 Atmospheric Iris Indigo
                primaryBevel: Color(red: 0.208, green: 0.357, blue: 0.769),
                secondary: Color(red: 1.000, green: 0.588, blue: 0.400),       // #FF9666 Dusk Apricot
                secondaryBevel: Color(red: 0.808, green: 0.427, blue: 0.251),
                softAlert: Color(red: 0.922, green: 0.443, blue: 0.478),
                softAlertBevel: Color(red: 0.741, green: 0.302, blue: 0.341),
                sky: Color(red: 0.220, green: 0.788, blue: 0.651),             // #38C9A6 Seafoam Jade
                skyBevel: Color(red: 0.141, green: 0.612, blue: 0.494),
                grape: Color(red: 0.608, green: 0.459, blue: 0.957),
                grapeBevel: Color(red: 0.459, green: 0.318, blue: 0.776),
                darkSurface: Color(red: 0.078, green: 0.090, blue: 0.141),     // #141724 Midnight Observatory
                darkElevated: Color(red: 0.106, green: 0.125, blue: 0.196),    // #1B2032
                lightSurface: Color(red: 0.957, green: 0.965, blue: 0.980),    // #F4F6FA
                lightElevated: Color(red: 0.988, green: 0.992, blue: 1.000),
                darkInk: Color(red: 0.914, green: 0.933, blue: 0.969),
                lightInk: Color(red: 0.129, green: 0.149, blue: 0.212)
            )

        case .playfulMatcha:
            return IrisThemePalette(
                primary: Color(red: 0.204, green: 0.780, blue: 0.482),         // #34C77B Fresh Matcha Pop
                primaryBevel: Color(red: 0.129, green: 0.604, blue: 0.353),
                secondary: Color(red: 0.545, green: 0.420, blue: 1.000),       // #8B6BFF Electric Lavender-Iris
                secondaryBevel: Color(red: 0.400, green: 0.286, blue: 0.808),
                softAlert: Color(red: 0.961, green: 0.451, blue: 0.459),
                softAlertBevel: Color(red: 0.776, green: 0.314, blue: 0.322),
                sky: Color(red: 0.267, green: 0.718, blue: 0.961),
                skyBevel: Color(red: 0.165, green: 0.545, blue: 0.769),
                grape: Color(red: 0.969, green: 0.718, blue: 0.192),           // #F7B731 Sunny Honey highlight
                grapeBevel: Color(red: 0.780, green: 0.549, blue: 0.106),
                darkSurface: Color(red: 0.102, green: 0.106, blue: 0.133),     // #1A1B22 Obsidian Charcoal
                darkElevated: Color(red: 0.137, green: 0.145, blue: 0.188),    // #232530
                lightSurface: Color(red: 0.973, green: 0.980, blue: 0.976),    // #F8FAF9
                lightElevated: Color(red: 0.996, green: 1.000, blue: 0.996),
                darkInk: Color(red: 0.922, green: 0.941, blue: 0.933),
                lightInk: Color(red: 0.145, green: 0.157, blue: 0.196)
            )
        }
    }
}

public struct IrisThemePalette {
    public let primary: Color
    public let primaryBevel: Color
    public let secondary: Color
    public let secondaryBevel: Color
    public let softAlert: Color
    public let softAlertBevel: Color
    public let sky: Color
    public let skyBevel: Color
    public let grape: Color
    public let grapeBevel: Color
    public let darkSurface: Color
    public let darkElevated: Color
    public let lightSurface: Color
    public let lightElevated: Color
    public let darkInk: Color
    public let lightInk: Color
}

// MARK: - Playful Design System Tokens (Option A Biophilic Sage & Amber Default)
public enum PlayfulColor {
    private static var palette: IrisThemePalette {
        AppSettings.shared.colorTheme.palette
    }

    // 1. Semantic Theme Tokens
    public static var primary: Color { palette.primary }
    public static var primaryBevel: Color { palette.primaryBevel }
    public static var secondary: Color { palette.secondary }
    public static var secondaryBevel: Color { palette.secondaryBevel }
    public static var softAlert: Color { palette.softAlert }
    public static var softAlertBevel: Color { palette.softAlertBevel }

    // 2. Preserved Legacy Aliases Routed Through Active Ergonomic Palette
    public static var mintGreen: Color { palette.primary }
    public static var mintGreenBevel: Color { palette.primaryBevel }

    public static var sunflower: Color { palette.secondary }
    public static var sunflowerBevel: Color { palette.secondaryBevel }

    public static var coral: Color { palette.softAlert }
    public static var coralBevel: Color { palette.softAlertBevel }

    public static var skyBlue: Color { palette.sky }
    public static var skyBlueBevel: Color { palette.skyBevel }

    public static var grape: Color { palette.grape }
    public static var grapeBevel: Color { palette.grapeBevel }

    // 3. Low-Halation Neutral & Ink Tones
    public static var slateBase: Color { palette.darkElevated }
    public static var slateBevel: Color { palette.darkSurface }
    public static var slateText: Color { palette.lightInk }

    public static var chalkBase: Color { palette.lightSurface }
    public static var chalkBevel: Color { Color(red: 0.855, green: 0.851, blue: 0.831) }

    public static func primaryText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? palette.darkInk : palette.lightInk
    }

    public static func secondaryText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? palette.darkInk.opacity(0.68) : palette.lightInk.opacity(0.65)
    }

    // 4. Adaptive Surface Colors (Avoids #000000 / #FFFFFF Halation)
    public static func cardBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? palette.darkSurface.opacity(0.95)
            : palette.lightElevated.opacity(0.96)
    }

    public static func elevatedBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? palette.darkElevated.opacity(0.92)
            : palette.lightSurface.opacity(0.95)
    }

    public static func cardBorder(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? palette.darkInk.opacity(0.14)
            : palette.lightInk.opacity(0.09)
    }

    public static func cardBottomBevel(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.black.opacity(0.42)
            : Color.black.opacity(0.10)
    }
}

public enum PlayfulRadius {
    public static let tiny: CGFloat = 6
    public static let icon: CGFloat = 8
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 11
    public static let large: CGFloat = 18
    public static let card: CGFloat = 22
    public static let pill: CGFloat = 999
}

// MARK: - Clean Liquid Glass Primary Button Style
public struct IrisPrimaryButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat

    public init(
        cornerRadius: CGFloat = PlayfulRadius.pill,
        horizontalPadding: CGFloat = 18,
        verticalPadding: CGFloat = 10
    ) {
        self.cornerRadius = cornerRadius
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(PlayfulColor.primary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
            )
            .opacity(configuration.isPressed ? 0.84 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

public extension View {
    func glassPrimaryButton(
        cornerRadius: CGFloat = PlayfulRadius.pill,
        horizontalPadding: CGFloat = 18,
        verticalPadding: CGFloat = 10
    ) -> some View {
        self.buttonStyle(
            IrisPrimaryButtonStyle(
                cornerRadius: cornerRadius,
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding
            )
        )
    }
}
