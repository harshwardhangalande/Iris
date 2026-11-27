import SwiftUI
import AppKit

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
        default: // "auto" or unrecognized value follows the global Iris Look setting
            return uiStyle == .playful ? .playful : .classic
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
                actionVerb: "Sip Water",
                accessibilityHint: "Log a quick hydration sip"
            )
        case "blink":
            return WellnessPopupCategorySpec(
                kind: "blink",
                categoryLabel: "EYE BLINK",
                actionSymbol: "eye.fill",
                actionVerb: "Blinked",
                accessibilityHint: "Confirm gentle eye blinks"
            )
        case "posture":
            return WellnessPopupCategorySpec(
                kind: "posture",
                categoryLabel: "POSTURE",
                actionSymbol: "figure.walk",
                actionVerb: "Sat Tall",
                accessibilityHint: "Confirm relaxed upright posture"
            )
        case "stretch":
            return WellnessPopupCategorySpec(
                kind: "stretch",
                categoryLabel: "STRETCH",
                actionSymbol: "figure.arms.open",
                actionVerb: "Stretched",
                accessibilityHint: "Confirm quick desk stretch"
            )
        case "breath":
            return WellnessPopupCategorySpec(
                kind: "breath",
                categoryLabel: "BREATH",
                actionSymbol: "wind",
                actionVerb: "Exhaled",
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
    public let categoryInk: RGBAColorSpec
    public let buttonBacking: Color
    public let buttonTextInk: Color
    public let buttonIconInk: Color
    public let buttonFill: Color
    public let buttonBorder: Color
    public let progressTrack: Color
    public let surfaceTint: Color
    public let hairlineTop: Color
    public let hairlineBottom: Color
    public let primaryText: Color
    public let secondaryText: Color
    public let shadowColor: Color

    /// Worst-case translucent composite surface against an opposing solid backdrop (white behind dark, black behind light).
    public static func worstCaseCompositeSurfaceRGB(colorScheme: ColorScheme, variant: WellnessPopupVisualVariant) -> RGBAColorSpec {
        let alpha: Double
        let base: (Double, Double, Double)
        let opposing: (Double, Double, Double)

        switch (colorScheme, variant) {
        case (.dark, .playful):
            alpha = 0.88; base = (0.094, 0.110, 0.137); opposing = (1.0, 1.0, 1.0)
        case (.dark, .classic):
            alpha = 0.80; base = (0.085, 0.095, 0.125); opposing = (1.0, 1.0, 1.0)
        case (.light, .playful):
            alpha = 0.90; base = (0.992, 0.988, 0.976); opposing = (0.0, 0.0, 0.0)
        case (.light, .classic):
            alpha = 0.84; base = (0.975, 0.975, 0.980); opposing = (0.0, 0.0, 0.0)
        @unknown default:
            alpha = 0.88; base = (0.094, 0.110, 0.137); opposing = (1.0, 1.0, 1.0)
        }
        return RGBAColorSpec(
            alpha * base.0 + (1.0 - alpha) * opposing.0,
            alpha * base.1 + (1.0 - alpha) * opposing.1,
            alpha * base.2 + (1.0 - alpha) * opposing.2
        )
    }

    public static func surfaceReferenceRGB(colorScheme: ColorScheme, variant: WellnessPopupVisualVariant) -> RGBAColorSpec {
        switch (colorScheme, variant) {
        case (.dark, .playful):
            return RGBAColorSpec(0.115, 0.130, 0.165)
        case (.dark, .classic):
            return RGBAColorSpec(0.115, 0.125, 0.155)
        case (.light, .playful):
            return RGBAColorSpec(0.975, 0.972, 0.958)
        case (.light, .classic):
            return RGBAColorSpec(0.960, 0.965, 0.975)
        @unknown default:
            return RGBAColorSpec(0.125, 0.145, 0.184)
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
                ? RGBAColorSpec(0.96, 0.97, 0.99)
                : RGBAColorSpec(0.06, 0.08, 0.12)
        }

        switch (kind, colorTheme, colorScheme) {
        // Light mode deepened ink tones (clear >= 5.6:1 even over dark backdrop bleed through glass)
        case ("water", _, .light):
            return RGBAColorSpec(0.030, 0.280, 0.490) // Deep Azure Cobalt
        case ("posture", .indigoApricot, .light):
            return RGBAColorSpec(0.520, 0.180, 0.030) // Deep Burnt Apricot
        case ("posture", _, .light):
            return RGBAColorSpec(0.450, 0.220, 0.000) // Deep Warm Ochre
        case ("blink", .indigoApricot, .light):
            return RGBAColorSpec(0.090, 0.210, 0.580) // Deep Iris Indigo
        case ("blink", _, .light):
            return RGBAColorSpec(0.030, 0.340, 0.230) // Deep Biophilic Emerald
        case ("stretch", _, .light):
            return RGBAColorSpec(0.540, 0.120, 0.110) // Deep Terracotta
        case ("breath", .playfulMatcha, .light):
            return RGBAColorSpec(0.420, 0.230, 0.000) // Deep Warm Honey-Bronze
        case ("breath", _, .light):
            return RGBAColorSpec(0.260, 0.150, 0.580) // Deep Iris Violet

        // Dark mode lifted luminous tones (clear >= 5.2:1 even over pure white backdrop bleed through glass)
        case ("water", _, .dark):
            return RGBAColorSpec(0.540, 0.850, 1.000)
        case ("posture", .indigoApricot, .dark):
            return RGBAColorSpec(1.000, 0.750, 0.610)
        case ("posture", _, .dark):
            return RGBAColorSpec(1.000, 0.780, 0.440)
        case ("blink", .indigoApricot, .dark):
            return RGBAColorSpec(0.680, 0.810, 1.000)
        case ("blink", _, .dark):
            return RGBAColorSpec(0.420, 0.910, 0.710)
        case ("stretch", _, .dark):
            return RGBAColorSpec(1.000, 0.680, 0.650)
        case ("breath", .playfulMatcha, .dark):
            return RGBAColorSpec(1.000, 0.820, 0.420)
        case ("breath", _, .dark):
            return RGBAColorSpec(0.840, 0.770, 1.000)

        default:
            return colorScheme == .dark
                ? RGBAColorSpec(0.420, 0.910, 0.710)
                : RGBAColorSpec(0.030, 0.340, 0.230)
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

        let surfaceTint: Color
        let hairlineTop: Color
        let hairlineBottom: Color
        let shadowColor: Color
        let progressTrack: Color

        switch variant {
        case .playful:
            let base = isDark ? palette.darkSurface : palette.lightElevated
            surfaceTint = reduceTransparency
                ? base
                : base.opacity(increaseContrast ? 0.96 : (isDark ? 0.88 : 0.90))
            hairlineTop = accent.opacity(increaseContrast ? 0.90 : (isDark ? 0.48 : 0.40))
            hairlineBottom = accent.opacity(increaseContrast ? 0.55 : (isDark ? 0.14 : 0.12))
            shadowColor = isDark
                ? Color.black.opacity(0.34)
                : Color.black.opacity(0.11)
            progressTrack = inkSpec.color.opacity(isDark ? 0.84 : 0.76)

        case .classic:
            if reduceTransparency {
                surfaceTint = Color(nsColor: .windowBackgroundColor)
            } else {
                surfaceTint = isDark
                    ? Color(red: 0.085, green: 0.095, blue: 0.125).opacity(increaseContrast ? 0.92 : 0.80)
                    : Color(red: 0.975, green: 0.975, blue: 0.980).opacity(increaseContrast ? 0.94 : 0.84)
            }
            hairlineTop = isDark
                ? Color.white.opacity(increaseContrast ? 0.54 : 0.24)
                : Color.black.opacity(increaseContrast ? 0.36 : 0.14)
            hairlineBottom = isDark
                ? Color.white.opacity(increaseContrast ? 0.28 : 0.08)
                : Color.black.opacity(increaseContrast ? 0.20 : 0.06)
            shadowColor = isDark
                ? Color.black.opacity(0.32)
                : Color.black.opacity(0.12)
            progressTrack = isDark
                ? Color.white.opacity(0.72)
                : Color.black.opacity(0.50)
        }

        let primaryText = isDark
            ? (increaseContrast ? Color.white : palette.darkInk)
            : (increaseContrast ? Color.black : palette.lightInk)
        let secondaryText = isDark
            ? palette.darkInk.opacity(increaseContrast ? 0.88 : 0.66)
            : palette.lightInk.opacity(increaseContrast ? 0.84 : 0.62)

        let buttonBacking: Color
        let buttonFill: Color
        let buttonBorder: Color
        let buttonTextInk: Color
        let buttonIconInk: Color

        if variant == .playful {
            // Solid elevated keycap backing prevents the 3D bevel slab beneath from muddying the button interior
            buttonBacking = isDark ? palette.darkElevated : palette.lightElevated
            buttonFill = increaseContrast
                ? inkSpec.color.opacity(0.16)
                : accent.opacity(isDark ? 0.14 : 0.11)
            buttonBorder = inkSpec.color.opacity(increaseContrast ? 0.72 : (isDark ? 0.38 : 0.28))
            buttonTextInk = inkSpec.color
            buttonIconInk = inkSpec.color
        } else {
            buttonBacking = Color.clear
            buttonFill = isDark
                ? Color.white.opacity(increaseContrast ? 0.22 : 0.12)
                : Color.black.opacity(increaseContrast ? 0.12 : 0.06)
            buttonBorder = isDark
                ? Color.white.opacity(increaseContrast ? 0.48 : 0.20)
                : Color.black.opacity(increaseContrast ? 0.34 : 0.13)
            buttonTextInk = primaryText
            buttonIconInk = inkSpec.color
        }

        return WellnessPopupPalette(
            accentBorder: accent,
            accentBevel: bevel,
            categoryInk: inkSpec,
            buttonBacking: buttonBacking,
            buttonTextInk: buttonTextInk,
            buttonIconInk: buttonIconInk,
            buttonFill: buttonFill,
            buttonBorder: buttonBorder,
            progressTrack: progressTrack,
            surfaceTint: surfaceTint,
            hairlineTop: hairlineTop,
            hairlineBottom: hairlineBottom,
            primaryText: primaryText,
            secondaryText: secondaryText,
            shadowColor: shadowColor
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
