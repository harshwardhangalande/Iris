import SwiftUI
import AppKit

// MARK: - Canonical 3-Style Reminder Architecture & Legacy Migration
public enum ReminderAnimationStyle: String, CaseIterable, Identifiable, Equatable, Sendable {
    case glassPill = "glassPill"
    case glassOrb = "glassOrb"
    case mascotCard = "mascotCard"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .glassPill: return "Glass Pill"
        case .glassOrb: return "Glass Orb"
        case .mascotCard: return "Mascot Card"
        }
    }

    public var subtitle: String {
        switch self {
        case .glassPill: return "Smoky droplet pill & auto-stack"
        case .glassOrb: return "Tiny blinking droplet that expands"
        case .mascotCard: return "Companion card matching Iris Look"
        }
    }

    public static func fromStoredValue(_ raw: String?) -> ReminderAnimationStyle? {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !normalized.isEmpty else {
            return nil
        }
        switch normalized {
        case "glasspill", "glass_pill", "glass-pill", "held", "combined":
            return .glassPill
        case "glassorb", "glass_orb", "glass-orb", "orb":
            return .glassOrb
        case "mascotcard", "mascot_card", "mascot-card", "auto", "playful", "pill":
            return .mascotCard
        default:
            return nil
        }
    }
}

public struct ReminderStyleMigration: Equatable, Sendable {
    public let style: ReminderAnimationStyle
    public let holdToConfirmEnabled: Bool
    public let shouldPersistMigration: Bool

    public static func migrate(
        rawValue: String?,
        hasStoredKey: Bool,
        alreadyMigrated: Bool,
        currentHoldToConfirm: Bool
    ) -> ReminderStyleMigration {
        // Fresh installs default to Glass Pill with Hold-to-confirm off.
        guard hasStoredKey else {
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        }

        let normalized = rawValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""

        if alreadyMigrated {
            let parsed = ReminderAnimationStyle.fromStoredValue(normalized)
            return ReminderStyleMigration(
                style: parsed ?? .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: parsed == nil
            )
        }

        switch normalized {
        case "auto", "playful", "pill", "mascotcard":
            return ReminderStyleMigration(
                style: .mascotCard,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        case "orb", "glassorb":
            return ReminderStyleMigration(
                style: .glassOrb,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        case "held":
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: true,
                shouldPersistMigration: true
            )
        case "combined", "glasspill":
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        default:
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        }
    }
}

// MARK: - Style Variant Resolution (Unified Playful + Classic Support)
public enum WellnessPopupVisualVariant: Equatable, Sendable {
    case playful
    case classic

    public static func resolve(reminderAnimation: String, uiStyle: IrisUIStyle) -> WellnessPopupVisualVariant {
        switch reminderAnimation.lowercased() {
        case "playful":
            return .playful
        case "pill":
            return .classic
        default: // "mascotCard", "auto", or unrecognized follows the global Iris Look setting
            return uiStyle == .playful ? .playful : .classic
        }
    }
}

// MARK: - User-Selectable Popup Size Presets (Small / Medium / Large Across All 3 Styles)
public enum WellnessPopupSize: String, CaseIterable, Identifiable, Equatable, Sendable {
    case small = "small"
    case medium = "medium"
    case large = "large"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    public var descriptionText: String {
        switch self {
        case .small: return "Compact footprint (28pt orb · 312pt card)"
        case .medium: return "Balanced default (34pt orb · 352pt card)"
        case .large: return "Spacious layout (42pt orb · 412pt card)"
        }
    }

    public var scaleFactor: CGFloat {
        switch self {
        case .small: return 0.86
        case .medium: return 1.00
        case .large: return 1.18
        }
    }

    // Mascot Card Metrics
    public var cardWidth: CGFloat {
        switch self {
        case .small: return 312
        case .medium: return 352
        case .large: return 412
        }
    }

    public var cardCornerRadius: CGFloat {
        switch self {
        case .small: return 18
        case .medium: return 20
        case .large: return 23
        }
    }

    public var cardPaddingH: CGFloat {
        switch self {
        case .small: return 10
        case .medium: return 12
        case .large: return 14
        }
    }

    public var cardPaddingV: CGFloat {
        switch self {
        case .small: return 10
        case .medium: return 12
        case .large: return 14
        }
    }

    public var cardRowSpacing: CGFloat {
        switch self {
        case .small: return 10
        case .medium: return 12
        case .large: return 14
        }
    }

    public var avatarDiscSize: CGFloat {
        switch self {
        case .small: return 34
        case .medium: return 40
        case .large: return 46
        }
    }

    public var mascotSize: CGFloat {
        switch self {
        case .small: return 26
        case .medium: return 31
        case .large: return 36
        }
    }

    public var categoryFontSize: CGFloat {
        switch self {
        case .small: return 9.5
        case .medium: return 10.5
        case .large: return 11.5
        }
    }

    public var headlineFontSize: CGFloat {
        switch self {
        case .small: return 12.0
        case .medium: return 13.0
        case .large: return 14.5
        }
    }

    public var cardActionMinHeight: CGFloat {
        switch self {
        case .small: return 28
        case .medium: return 28
        case .large: return 32
        }
    }

    public var cardActionFontSize: CGFloat {
        switch self {
        case .small: return 11.0
        case .medium: return 11.5
        case .large: return 12.5
        }
    }

    // Glass Pill Metrics
    public var pillMaxWidth: CGFloat {
        switch self {
        case .small: return 256
        case .medium: return 296
        case .large: return 350
        }
    }

    public var pillHeight: CGFloat {
        switch self {
        case .small: return 36
        case .medium: return 42
        case .large: return 48
        }
    }

    public var pillIconCircleSize: CGFloat {
        switch self {
        case .small: return 22
        case .medium: return 26
        case .large: return 31
        }
    }

    public var pillPaddingH: CGFloat {
        switch self {
        case .small: return 11
        case .medium: return 13
        case .large: return 16
        }
    }

    public var pillPaddingV: CGFloat {
        switch self {
        case .small: return 7
        case .medium: return 9
        case .large: return 11
        }
    }

    public var confirmButtonDiameter: CGFloat {
        switch self {
        case .small: return 34
        case .medium: return 38
        case .large: return 44
        }
    }

    public var stackShadowPillWidth: CGFloat {
        switch self {
        case .small: return 232
        case .medium: return 268
        case .large: return 318
        }
    }

    // Glass Orb Metrics
    public var orbDiameter: CGFloat {
        switch self {
        case .small: return 28
        case .medium: return 34
        case .large: return 42
        }
    }

    public var postureRiseTravelDistance: CGFloat {
        switch self {
        case .small: return 120
        case .medium: return 140
        case .large: return 160
        }
    }
}

// MARK: - Contrast-Safe RGBA Color Pair (Testable Without UI Window Host)
public struct RGBAColorSpec: Equatable, Sendable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    public var relativeLuminance: Double {
        func linearize(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    public func contrastRatio(against other: RGBAColorSpec) -> Double {
        let l1 = relativeLuminance
        let l2 = other.relativeLuminance
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}

// MARK: - Text Balance Helper (Prevents Awkward Short Orphan Last Words)
public enum WellnessPopupTextLayout {
    public static func balanceTrailingOrphan(_ text: String) -> String {
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count >= 3,
              let last = words.last,
              last.count <= 6,
              words[words.count - 2].count <= 9 else {
            return text
        }
        let head = words.dropLast(2).joined(separator: " ")
        let tail = "\(words[words.count - 2])\u{00A0}\(last)"
        return head.isEmpty ? tail : "\(head) \(tail)"
    }
}

// MARK: - Per-Reminder Category Metadata & Context Icons (macOS 13 Safe SF Symbols)
public struct WellnessPopupCategorySpec: Equatable, Sendable {
    public let kind: String
    public let categoryLabel: String
    public let actionSymbol: String
    public let actionVerb: String
    public let accessibilityHint: String

    public static func forKind(_ kind: String) -> WellnessPopupCategorySpec {
        switch kind {
        case "water":
            return WellnessPopupCategorySpec(
                kind: "water",
                categoryLabel: "HYDRATION",
                actionSymbol: "drop.fill",
                actionVerb: "Sip",
                accessibilityHint: "Log a quick hydration sip"
            )
        case "blink":
            return WellnessPopupCategorySpec(
                kind: "blink",
                categoryLabel: "EYE BLINK",
                actionSymbol: "eye.fill",
                actionVerb: "Blink",
                accessibilityHint: "Confirm gentle eye blinks"
            )
        case "posture":
            return WellnessPopupCategorySpec(
                kind: "posture",
                categoryLabel: "POSTURE",
                actionSymbol: "figure.walk",
                actionVerb: "Sit Up",
                accessibilityHint: "Confirm relaxed upright posture"
            )
        case "stretch":
            return WellnessPopupCategorySpec(
                kind: "stretch",
                categoryLabel: "STRETCH",
                actionSymbol: "figure.arms.open",
                actionVerb: "Stretch",
                accessibilityHint: "Confirm quick desk stretch"
            )
        case "breath":
            return WellnessPopupCategorySpec(
                kind: "breath",
                categoryLabel: "BREATH",
                actionSymbol: "wind",
                actionVerb: "Exhale",
                accessibilityHint: "Confirm slow deep exhale"
            )
        default:
            return WellnessPopupCategorySpec(
                kind: kind,
                categoryLabel: "WELLNESS",
                actionSymbol: "checkmark.circle.fill",
                actionVerb: "Done",
                accessibilityHint: "Complete reminder"
            )
        }
    }
}

// MARK: - Accessible Theme Surface & Accent Ink Palette (WCAG AA >= 4.5:1 Verified)
public struct WellnessPopupPalette: Sendable {
    public let accentBorder: Color
    public let accentBevel: Color
    public let accentWash: Color
    public let categoryInk: RGBAColorSpec
    public let avatarDiscFill: Color
    public let avatarRingColor: Color
    public let buttonBacking: Color
    public let buttonBevel: Color
    public let buttonTextInk: Color
    public let buttonTextInkSpec: RGBAColorSpec
    public let buttonIconInk: Color
    public let buttonFill: Color
    public let buttonFillSpec: RGBAColorSpec?
    public let buttonBorder: Color
    public let progressTrack: Color
    public let progressFill: Color
    public let surfaceBase: Color
    public let innerTopHighlight: Color
    public let outerBorder: Color
    public let primaryText: Color
    public let secondaryText: Color
    public let contactShadowColor: Color
    public let dropShadowColor: Color

    /// Worst-case translucent composite surface accounting for system HUD material clamping behind the scrim.
    public static func worstCaseCompositeSurfaceRGB(colorScheme: ColorScheme, variant: WellnessPopupVisualVariant) -> RGBAColorSpec {
        let alpha: Double
        let base: (Double, Double, Double)
        let opposing: (Double, Double, Double)

        switch (colorScheme, variant) {
        case (.dark, .playful), (.dark, .classic):
            alpha = 0.78; base = (0.185, 0.205, 0.245); opposing = (0.35, 0.35, 0.38)
        case (.light, .playful), (.light, .classic):
            alpha = 0.86; base = (0.975, 0.975, 0.985); opposing = (0.0, 0.0, 0.0)
        @unknown default:
            alpha = 0.78; base = (0.185, 0.205, 0.245); opposing = (0.35, 0.35, 0.38)
        }
        return RGBAColorSpec(
            alpha * base.0 + (1.0 - alpha) * opposing.0,
            alpha * base.1 + (1.0 - alpha) * opposing.1,
            alpha * base.2 + (1.0 - alpha) * opposing.2
        )
    }

    public static func surfaceReferenceRGB(colorScheme: ColorScheme, variant: WellnessPopupVisualVariant) -> RGBAColorSpec {
        switch colorScheme {
        case .dark:
            return RGBAColorSpec(0.185, 0.205, 0.245)
        case .light:
            return RGBAColorSpec(0.975, 0.975, 0.985)
        @unknown default:
            return RGBAColorSpec(0.185, 0.205, 0.245)
        }
    }

    public static func accessibleInkSpec(
        kind: String,
        colorTheme: IrisColorTheme,
        colorScheme: ColorScheme,
        increaseContrast: Bool = false
    ) -> RGBAColorSpec {
        if increaseContrast {
            return colorScheme == .dark
                ? RGBAColorSpec(0.97, 0.98, 1.00)
                : RGBAColorSpec(0.05, 0.07, 0.11)
        }

        switch (kind, colorTheme, colorScheme) {
        // Light mode deepened ink tones (>= 5.9:1 on frosted porcelain surface)
        case ("water", _, .light):
            return RGBAColorSpec(0.030, 0.280, 0.490)
        case ("posture", .indigoApricot, .light):
            return RGBAColorSpec(0.520, 0.180, 0.030)
        case ("posture", _, .light):
            return RGBAColorSpec(0.450, 0.220, 0.000)
        case ("blink", .indigoApricot, .light):
            return RGBAColorSpec(0.090, 0.210, 0.580)
        case ("blink", _, .light):
            return RGBAColorSpec(0.030, 0.340, 0.230)
        case ("stretch", _, .light):
            return RGBAColorSpec(0.540, 0.120, 0.110)
        case ("breath", .playfulMatcha, .light):
            return RGBAColorSpec(0.420, 0.230, 0.000)
        case ("breath", _, .light):
            return RGBAColorSpec(0.260, 0.150, 0.580)

        // Dark mode lifted luminous tones (>= 6.6:1 on translucent slate surface)
        case ("water", _, .dark):
            return RGBAColorSpec(0.560, 0.870, 1.000)
        case ("posture", .indigoApricot, .dark):
            return RGBAColorSpec(1.000, 0.780, 0.640)
        case ("posture", _, .dark):
            return RGBAColorSpec(1.000, 0.810, 0.460)
        case ("blink", .indigoApricot, .dark):
            return RGBAColorSpec(0.720, 0.840, 1.000)
        case ("blink", _, .dark):
            return RGBAColorSpec(0.460, 0.930, 0.740)
        case ("stretch", _, .dark):
            return RGBAColorSpec(1.000, 0.720, 0.690)
        case ("breath", .playfulMatcha, .dark):
            return RGBAColorSpec(1.000, 0.840, 0.460)
        case ("breath", _, .dark):
            return RGBAColorSpec(0.860, 0.800, 1.000)

        default:
            return colorScheme == .dark
                ? RGBAColorSpec(0.460, 0.930, 0.740)
                : RGBAColorSpec(0.030, 0.340, 0.230)
        }
    }

    /// Filled CTA button fill, 3D bevel, and verified >= 4.5:1 foreground ink for Playful style.
    public static func playfulButtonSpecs(kind: String) -> (fill: RGBAColorSpec, bevel: RGBAColorSpec, ink: RGBAColorSpec) {
        switch kind {
        case "water":
            return (RGBAColorSpec(0.10, 0.44, 0.70), RGBAColorSpec(0.05, 0.26, 0.46), RGBAColorSpec(1.0, 1.0, 1.0))
        case "blink":
            return (RGBAColorSpec(0.07, 0.46, 0.32), RGBAColorSpec(0.03, 0.27, 0.18), RGBAColorSpec(1.0, 1.0, 1.0))
        case "posture":
            return (RGBAColorSpec(0.91, 0.62, 0.23), RGBAColorSpec(0.60, 0.36, 0.08), RGBAColorSpec(0.102, 0.078, 0.039))
        case "stretch":
            return (RGBAColorSpec(0.76, 0.27, 0.25), RGBAColorSpec(0.48, 0.13, 0.12), RGBAColorSpec(1.0, 1.0, 1.0))
        case "breath":
            return (RGBAColorSpec(0.42, 0.30, 0.76), RGBAColorSpec(0.24, 0.15, 0.50), RGBAColorSpec(1.0, 1.0, 1.0))
        default:
            return (RGBAColorSpec(0.16, 0.46, 0.44), RGBAColorSpec(0.08, 0.28, 0.26), RGBAColorSpec(1.0, 1.0, 1.0))
        }
    }

    public static func resolve(
        kind: String,
        variant: WellnessPopupVisualVariant,
        colorTheme: IrisColorTheme,
        colorScheme: ColorScheme,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) -> WellnessPopupPalette {
        let palette = colorTheme.palette
        let accent: Color
        let bevel: Color

        switch kind {
        case "water":
            accent = palette.sky
            bevel = palette.skyBevel
        case "posture":
            accent = palette.secondary
            bevel = palette.secondaryBevel
        case "blink":
            accent = palette.primary
            bevel = palette.primaryBevel
        case "stretch":
            accent = palette.softAlert
            bevel = palette.softAlertBevel
        case "breath":
            accent = palette.grape
            bevel = palette.grapeBevel
        default:
            accent = palette.primary
            bevel = palette.primaryBevel
        }

        let isDark = colorScheme == .dark
        let inkSpec = accessibleInkSpec(
            kind: kind,
            colorTheme: colorTheme,
            colorScheme: colorScheme,
            increaseContrast: increaseContrast
        )

        // Round 2 translucent surface stays visibly lighter than pure black and clearly separated from white.
        let surfaceBase: Color
        if reduceTransparency {
            surfaceBase = isDark
                ? Color(.sRGB, red: 0.19, green: 0.21, blue: 0.25, opacity: 1.0)
                : Color(nsColor: .windowBackgroundColor)
        } else if isDark {
            surfaceBase = Color(.sRGB, red: 0.185, green: 0.205, blue: 0.245, opacity: increaseContrast ? 0.94 : 0.78)
        } else {
            surfaceBase = Color(.sRGB, red: 0.975, green: 0.975, blue: 0.985, opacity: increaseContrast ? 0.94 : 0.86)
        }

        let washOpacity: Double
        if reduceTransparency {
            washOpacity = variant == .playful ? (isDark ? 0.11 : 0.08) : (isDark ? 0.08 : 0.06)
        } else if increaseContrast {
            washOpacity = 0.07
        } else {
            washOpacity = variant == .playful ? (isDark ? 0.12 : 0.10) : (isDark ? 0.10 : 0.08)
        }
        let accentWash = accent.opacity(washOpacity)

        let innerTopHighlight = isDark
            ? Color.white.opacity(increaseContrast ? 0.36 : 0.22)
            : Color.white.opacity(increaseContrast ? 0.92 : 0.80)

        let outerBorder = isDark
            ? Color.white.opacity(increaseContrast ? 0.56 : 0.15)
            : Color.black.opacity(increaseContrast ? 0.42 : 0.12)

        let contactShadowColor = isDark
            ? Color.black.opacity(0.36)
            : Color.black.opacity(0.07)

        let dropShadowColor = isDark
            ? Color.black.opacity(0.32)
            : Color.black.opacity(0.11)

        let avatarDiscFill = isDark
            ? Color(.sRGB, red: 0.105, green: 0.115, blue: 0.145, opacity: 1.0)
            : Color(.sRGB, red: 0.135, green: 0.145, blue: 0.175, opacity: 1.0)
        let avatarRingColor = increaseContrast
            ? inkSpec.color
            : accent.opacity(variant == .playful ? (isDark ? 0.72 : 0.80) : (isDark ? 0.54 : 0.62))

        let progressTrack = isDark
            ? Color.white.opacity(0.07)
            : Color.black.opacity(0.05)
        let progressFill = variant == .playful
            ? inkSpec.color.opacity(isDark ? 0.78 : 0.72)
            : (isDark ? Color.white.opacity(0.40) : Color.black.opacity(0.28))

        let primaryText = isDark
            ? (increaseContrast ? Color.white : Color(.sRGB, red: 0.955, green: 0.965, blue: 0.985, opacity: 1.0))
            : (increaseContrast ? Color.black : Color(.sRGB, red: 0.08, green: 0.10, blue: 0.13, opacity: 1.0))
        let secondaryText = isDark
            ? Color.white.opacity(increaseContrast ? 0.86 : 0.65)
            : Color.black.opacity(increaseContrast ? 0.82 : 0.60)

        let buttonBacking: Color
        let buttonBevel: Color
        let buttonFill: Color
        let buttonFillSpec: RGBAColorSpec?
        let buttonBorder: Color
        let buttonTextInk: Color
        let buttonTextInkSpec: RGBAColorSpec
        let buttonIconInk: Color

        if variant == .playful {
            let cta = playfulButtonSpecs(kind: kind)
            buttonBacking = cta.fill.color
            buttonBevel = cta.bevel.color
            buttonFill = cta.fill.color
            buttonFillSpec = cta.fill
            buttonBorder = increaseContrast
                ? cta.ink.color.opacity(0.65)
                : Color.white.opacity(isDark ? 0.18 : 0.25)
            buttonTextInk = cta.ink.color
            buttonTextInkSpec = cta.ink
            buttonIconInk = cta.ink.color
        } else {
            let classicInk = isDark
                ? RGBAColorSpec(0.955, 0.965, 0.985)
                : RGBAColorSpec(0.08, 0.10, 0.13)
            buttonBacking = Color.clear
            buttonBevel = Color.clear
            buttonFill = isDark
                ? Color.white.opacity(increaseContrast ? 0.24 : 0.14)
                : Color.black.opacity(increaseContrast ? 0.14 : 0.065)
            buttonFillSpec = nil
            buttonBorder = isDark
                ? Color.white.opacity(increaseContrast ? 0.54 : 0.20)
                : Color.black.opacity(increaseContrast ? 0.40 : 0.13)
            buttonTextInk = classicInk.color
            buttonTextInkSpec = classicInk
            buttonIconInk = inkSpec.color
        }

        return WellnessPopupPalette(
            accentBorder: accent,
            accentBevel: bevel,
            accentWash: accentWash,
            categoryInk: inkSpec,
            avatarDiscFill: avatarDiscFill,
            avatarRingColor: avatarRingColor,
            buttonBacking: buttonBacking,
            buttonBevel: buttonBevel,
            buttonTextInk: buttonTextInk,
            buttonTextInkSpec: buttonTextInkSpec,
            buttonIconInk: buttonIconInk,
            buttonFill: buttonFill,
            buttonFillSpec: buttonFillSpec,
            buttonBorder: buttonBorder,
            progressTrack: progressTrack,
            progressFill: progressFill,
            surfaceBase: surfaceBase,
            innerTopHighlight: innerTopHighlight,
            outerBorder: outerBorder,
            primaryText: primaryText,
            secondaryText: secondaryText,
            contactShadowColor: contactShadowColor,
            dropShadowColor: dropShadowColor
        )
    }
}

// MARK: - Top-Center Continuous Rounded Rect Perimeter Shape for Rim Countdown
/// Traces clockwise from top-center around a continuous rounded rectangle so `.trim(from: 0, to: p)`
/// animates cleanly along the rim without starting mid-edge at 3 o'clock.
public struct TopCenterRoundedRectPerimeter: Shape {
    public var cornerRadius: CGFloat

    public init(cornerRadius: CGFloat) {
        self.cornerRadius = cornerRadius
    }

    public func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, min(rect.width, rect.height) / 2.0)
        var p = Path()
        guard rect.width > 0, rect.height > 0 else { return p }

        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        p.closeSubpath()
        return p
    }
}

// MARK: - Single-Owner Hover-Pausable Countdown Controller
/// Drives the rim countdown line cleanly only while visible and unpaused.
/// Guaranteed zero timer/CPU activity when paused by hover or once dismissed.
public final class WellnessCountdownController: ObservableObject {
    @Published public private(set) var remainingFraction: Double = 1.0
    @Published public private(set) var isPaused: Bool = false

    private var totalDuration: TimeInterval = 0
    private var remainingTime: TimeInterval = 0
    private var lastTickTime: Date?
    private var tickTimer: Timer?
    private var onExpire: (() -> Void)?
    private var hasCompleted: Bool = false

    public init() {}

    deinit {
        stop()
    }

    public func start(duration: TimeInterval, initialPause: Bool = false, onExpire: @escaping () -> Void) {
        stop()
        guard duration > 0 else {
            remainingFraction = 0
            return
        }
        self.totalDuration = duration
        self.remainingTime = duration
        self.remainingFraction = 1.0
        self.onExpire = onExpire
        self.hasCompleted = false
        self.isPaused = initialPause
        if !initialPause {
            scheduleTickTimer()
        }
    }

    public func setPaused(_ paused: Bool) {
        guard totalDuration > 0, !hasCompleted, isPaused != paused else { return }
        if paused {
            flushElapsedTime()
            tickTimer?.invalidate()
            tickTimer = nil
            isPaused = true
        } else {
            isPaused = false
            scheduleTickTimer()
        }
    }

    /// Deterministic test & simulation step helper.
    public func advance(by elapsed: TimeInterval) {
        guard totalDuration > 0, !hasCompleted, !isPaused, elapsed > 0 else { return }
        remainingTime = max(0, remainingTime - elapsed)
        remainingFraction = max(0, min(1, remainingTime / totalDuration))
        if remainingTime <= 0 {
            completeCountdown()
        }
    }

    public func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        lastTickTime = nil
        onExpire = nil
    }

    private func scheduleTickTimer() {
        tickTimer?.invalidate()
        lastTickTime = Date()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.flushElapsedTime()
        }
    }

    private func flushElapsedTime() {
        guard !isPaused, !hasCompleted, totalDuration > 0 else { return }
        let now = Date()
        let dt = max(0, now.timeIntervalSince(lastTickTime ?? now))
        lastTickTime = now
        remainingTime = max(0, remainingTime - dt)
        remainingFraction = max(0, min(1, remainingTime / totalDuration))
        if remainingTime <= 0 {
            completeCountdown()
        }
    }

    private func completeCountdown() {
        guard !hasCompleted else { return }
        hasCompleted = true
        let callback = onExpire
        stop()
        callback?()
    }
}
