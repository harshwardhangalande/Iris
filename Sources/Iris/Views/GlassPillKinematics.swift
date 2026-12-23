import AppKit
import SwiftUI

// MARK: - Single-Clock State Machine Phases for Glass Pill Choreography

public enum GlassPillPhase: Equatable, Sendable {
    case hidden
    case entering(startedAt: Date)       // 0-0.2s unfold + L->R reveal + rise (1.5h)
    case splitting(startedAt: Date)      // 0.15s delay + 0.55s ease-out check split
    case holding(startedAt: Date)        // subtle float (6.5pt / 2s, paused on hover) + hold progress
    case confirmExiting(startedAt: Date) // 0.10s liquid bridge + 0.25s text blur & droplet collapse
    case parkedExiting(startedAt: Date)  // 0.60s merge + shrink + top-center flight to parked orb
}

// MARK: - Measured Proportions Relative to Pill Height `h`

public struct GlassPillGeometry: Equatable, Sendable {
    public let h: CGFloat
    public let scaleFactor: CGFloat
    public let sidePadding: CGFloat         // ~0.43h
    public let iconWidth: CGFloat           // ~0.21h
    public let iconToTextGap: CGFloat       // ~0.15h
    public let textFontSize: CGFloat        // ~0.29h (keeps 16-char label near ~3.4h total width)
    public let basePillWidth: CGFloat       // ~3.40h minimum for ~16 chars
    public let maxPillWidth: CGFloat
    public let checkDiameter: CGFloat       // h (1.00h)
    public let checkGap: CGFloat            // ~0.17h
    public let checkGlyphWidth: CGFloat     // ~0.29h
    public let checkStrokeWidth: CGFloat
    public let pillSplitShiftLeft: CGFloat  // (h + gap) / 2 ~= 0.585h
    public let riseTravel: CGFloat          // 1.50h
    public let parkedOrbDiameter: CGFloat   // ~0.35h
    public let parkedOrbIconWidth: CGFloat  // ~0.14h
    public let stackPitch: CGFloat          // ~1.55h center-to-center
    public let stackCollapseSlide: CGFloat  // ~0.85h

    public init(metrics: WellnessPopupMetrics) {
        let baseH = metrics.pillHeight
        self.h = baseH
        self.scaleFactor = metrics.scaleFactor
        self.sidePadding = round(baseH * 0.43 * 2.0) / 2.0
        self.iconWidth = max(9.0, baseH * 0.21)
        self.iconToTextGap = max(5.5, baseH * 0.15)
        self.textFontSize = (round(baseH * (16.0 / 52.0) * 2.0) / 2.0)
        self.basePillWidth = round(baseH * 3.40)
        self.maxPillWidth = max(round(baseH * 3.40), metrics.pillMaxWidth)
        self.checkDiameter = max(28, baseH)
        self.checkGap = max(6.0, baseH * 0.17)
        self.checkGlyphWidth = max(10.0, baseH * 0.29)
        self.checkStrokeWidth = max(2.0, baseH * 0.056)
        self.pillSplitShiftLeft = (max(28, baseH) + max(6.0, baseH * 0.17)) * 0.5
        self.riseTravel = round(baseH * 1.50)
        let orbDiameter = max(28.0, round(baseH * 0.50 * 2.0) / 2.0)
        self.parkedOrbDiameter = orbDiameter
        self.parkedOrbIconWidth = max(12.0, round(orbDiameter * 0.46 * 2.0) / 2.0)
        self.stackPitch = IrisDesign.Reminder.pillPitch * metrics.scaleFactor
        self.stackCollapseSlide = round(baseH * 0.85)
    }

    public func pillSize(for title: String, badgeWidth: CGFloat = 0) -> CGSize {
        let font = NSFont.systemFont(ofSize: textFontSize, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let singleLineWidth = ceil((title as NSString).size(withAttributes: attrs).width)
        let extraBadge = badgeWidth > 0 ? (badgeWidth + iconToTextGap) : 0
        let chromeWidth = (sidePadding * 2.0) + iconWidth + iconToTextGap + extraBadge
        let rawWidth = chromeWidth + singleLineWidth

        if rawWidth <= maxPillWidth {
            return CGSize(width: max(basePillWidth, ceil(rawWidth)), height: h)
        }

        let maxTextWidth = max(60.0, maxPillWidth - chromeWidth)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        let wrappedAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraph
        ]
        let bounding = (title as NSString).boundingRect(
            with: NSSize(width: maxTextWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: wrappedAttrs
        )
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let twoLineMax = ceil(lineHeight * 2.0)
        let clampedTextH = min(twoLineMax, max(lineHeight, ceil(bounding.height)))
        let wrappedPillH = max(h, ceil(clampedTextH + max(16.0, h * 0.58)))
        return CGSize(width: maxPillWidth, height: wrappedPillH)
    }

    public func pillWidth(for title: String, badgeWidth: CGFloat = 0) -> CGFloat {
        pillSize(for: title, badgeWidth: badgeWidth).width
    }
}

// MARK: - Palette Resolution (Iris Theme Default + Reference Comparison + Accessibility)

public struct GlassPillPalette: Sendable {
    public let pillBodyColor: Color
    public let pillBodySpec: RGBAColorSpec
    public let checkBodyColor: Color
    public let topSpecularRimColor: Color
    public let lowerLavenderRimColor: Color
    public let innerGlowColor: Color
    public let innerGlowSecondaryColor: Color
    public let rainbowColors: [Color]
    public let prismaticColors: [Color]
    public let textInk: Color
    public let textInkSpec: RGBAColorSpec
    public let checkInk: Color
    public let holdProgressColor: Color
    public let rippleColor: Color
    public let hairlineBorderColor: Color
    public let liquidGlassTint: Color
    public let checkLiquidGlassTint: Color
    public let usesDarkGlassSurface: Bool

    /// Reference & attenuated white-backdrop luminance model for WCAG contrast verification:
    /// On macOS 26+, `Glass.clear.tint(#0A080E @ 0.46)` attenuates pure `#FFFFFF` to ~38% brightness (~0.38 sRGB),
    /// matching our empirical live panel measurements while letting wallpaper stripes lens cleanly through.
    public static func worstCaseCompositeSurfaceRGB(
        colorScheme: ColorScheme,
        preset: OrbColorPreset,
        reduceTransparency: Bool,
        increaseContrast: Bool,
        usesNativeGlass: Bool = true
    ) -> RGBAColorSpec {
        let pal = resolve(
            preset: preset,
            colorTheme: .biophilicSage,
            kind: "water",
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        if reduceTransparency {
            return pal.pillBodySpec
        }
        if usesNativeGlass {
            // Empirical native Glass.clear attenuation on pure #FFFFFF backdrop (~38% at 0.46 tint alpha, darker under Increase Contrast)
            let residualBright: Double = 0.68
            return RGBAColorSpec(
                pal.pillBodySpec.r * pal.pillBodySpec.a + (1.0 - pal.pillBodySpec.a) * residualBright,
                pal.pillBodySpec.g * pal.pillBodySpec.a + (1.0 - pal.pillBodySpec.a) * residualBright,
                max(0.11, pal.pillBodySpec.b * pal.pillBodySpec.a + (1.0 - pal.pillBodySpec.a) * residualBright)
            )
        }
        let opposing = 0.72 // NSVisualEffectView(.hudWindow) pre-dims white backdrops before fallback tint blends
        return RGBAColorSpec(
            pal.pillBodySpec.r * pal.pillBodySpec.a + opposing * (1.0 - pal.pillBodySpec.a),
            pal.pillBodySpec.g * pal.pillBodySpec.a + opposing * (1.0 - pal.pillBodySpec.a),
            pal.pillBodySpec.b * pal.pillBodySpec.a + opposing * (1.0 - pal.pillBodySpec.a)
        )
    }

    public static func resolve(
        preset: OrbColorPreset,
        colorTheme: IrisColorTheme,
        kind: String,
        colorScheme: ColorScheme,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) -> GlassPillPalette {
        let p = colorTheme.palette
        let accent: Color
        switch kind {
        case "water": accent = p.sky
        case "posture": accent = p.secondary
        case "breath": accent = p.grape
        case "stretch": accent = p.softAlert
        default: accent = p.primary
        }

        // Light mode + Reduce Transparency falls back to crisp solid porcelain; otherwise moderate dark glass (#0B0910)
        // tuned to ~38% brightness over white pages keeps white ink legible across dark, white & busy wallpapers.
        let useSolidLightFallback = reduceTransparency && colorScheme == .light
        let bodySpec: RGBAColorSpec
        let checkSpec: RGBAColorSpec
        let inkSpec: RGBAColorSpec

        if useSolidLightFallback {
            bodySpec = RGBAColorSpec(0.935, 0.945, 0.968, 1.0)
            checkSpec = RGBAColorSpec(0.885, 0.900, 0.935, 1.0)
            inkSpec = increaseContrast
                ? RGBAColorSpec(0.02, 0.04, 0.07, 1.0)
                : RGBAColorSpec(0.06, 0.08, 0.12, 1.0)
        } else {
            let bodyAlpha = reduceTransparency ? 1.0 : (increaseContrast ? 0.62 : 0.46)
            let checkAlpha = reduceTransparency ? 1.0 : (increaseContrast ? 0.68 : 0.52)
            bodySpec = RGBAColorSpec(0.043, 0.035, 0.063, bodyAlpha)  // #0B0910 moderate dark glass tint
            checkSpec = RGBAColorSpec(0.027, 0.020, 0.043, checkAlpha) // #07050B slightly darker check button
            inkSpec = RGBAColorSpec(1.0, 1.0, 1.0, increaseContrast ? 1.0 : 0.98)
        }

        // Theme accent tints ONLY the subtle warm inner glow under text (never flooding the glass body)
        let innerGlowPrimary: Color
        let innerGlowWarm: Color
        if preset == .reference {
            innerGlowPrimary = Color(.sRGB, red: 0.259, green: 0.212, blue: 0.310, opacity: 0.22) // #42364F subtle rose-purple
            innerGlowWarm = Color(.sRGB, red: 0.72, green: 0.36, blue: 0.52, opacity: 0.18)
        } else {
            innerGlowPrimary = accent.opacity(0.16)
            innerGlowWarm = Color(.sRGB, red: 0.78, green: 0.44, blue: 0.54, opacity: 0.14)
        }

        let rimOpacity: Double = increaseContrast ? 0.62 : 0.32
        let prismaticStops: [Color] = [
            Color(.sRGB, red: 0.98, green: 0.42, blue: 0.74, opacity: rimOpacity), // pink
            Color(.sRGB, red: 0.58, green: 0.42, blue: 1.00, opacity: rimOpacity), // violet
            Color(.sRGB, red: 0.30, green: 0.76, blue: 1.00, opacity: rimOpacity), // blue
            Color(.sRGB, red: 1.00, green: 0.58, blue: 0.28, opacity: rimOpacity), // orange
            Color(.sRGB, red: 0.98, green: 0.42, blue: 0.74, opacity: rimOpacity)  // seamless angular wrap
        ]

        // Fallback fill (macOS 13-25 behind VisualEffectBlur): slightly higher alpha over HUD blur so white ink stays >= 4.5:1
        let fallbackFillColor = useSolidLightFallback
            ? bodySpec.color
            : Color(.sRGB, red: 0.055, green: 0.048, blue: 0.078, opacity: reduceTransparency ? 1.0 : (increaseContrast ? 0.78 : 0.58))
        let fallbackCheckColor = useSolidLightFallback
            ? checkSpec.color
            : Color(.sRGB, red: 0.036, green: 0.028, blue: 0.056, opacity: reduceTransparency ? 1.0 : (increaseContrast ? 0.84 : 0.64))

        return GlassPillPalette(
            pillBodyColor: fallbackFillColor,
            pillBodySpec: bodySpec,
            checkBodyColor: fallbackCheckColor,
            topSpecularRimColor: useSolidLightFallback
                ? Color.white.opacity(0.85)
                : Color.white.opacity(increaseContrast ? 0.58 : 0.32),
            lowerLavenderRimColor: Color(.sRGB, red: 0.56, green: 0.55, blue: 0.74, opacity: increaseContrast ? 0.72 : 0.28),
            innerGlowColor: innerGlowPrimary,
            innerGlowSecondaryColor: innerGlowWarm,
            rainbowColors: prismaticStops,
            prismaticColors: prismaticStops,
            textInk: inkSpec.color,
            textInkSpec: inkSpec,
            checkInk: inkSpec.color,
            holdProgressColor: preset == .reference
                ? Color(.sRGB, red: 0.72, green: 0.68, blue: 0.94, opacity: 1.0)
                : accent,
            rippleColor: preset == .reference
                ? Color(.sRGB, red: 0.64, green: 0.63, blue: 0.84, opacity: 1.0)
                : accent.opacity(0.75),
            hairlineBorderColor: useSolidLightFallback
                ? Color.black.opacity(increaseContrast ? 0.55 : 0.16)
                : Color.white.opacity(increaseContrast ? 0.58 : 0.18),
            liquidGlassTint: bodySpec.color,
            checkLiquidGlassTint: checkSpec.color,
            usesDarkGlassSurface: !useSolidLightFallback
        )
    }
}

// MARK: - Single-Clock State Snapshot

public struct GlassPillRippleSample: Equatable, Sendable {
    public let progress: CGFloat  // 0...1
    public let opacity: Double    // 0...1
}

public struct GlassPillFrameState: Equatable, Sendable {
    public let phase: GlassPillPhase
    public let elapsed: TimeInterval
    public let widthFraction: CGFloat        // 0.60 -> 1.00 during 0-0.2s entrance unfold
    public let riseProgress: CGFloat         // 0.0 (below screen) -> 1.0 (settled)
    public let holdFloatOffsetY: CGFloat     // negative moves upward (~6.5pt / 2s, 0 in Reduce Motion)
    public let pillOffsetX: CGFloat          // normalized multiples of h (left negative during check split)
    public let pillOpacity: Double
    public let textRevealProgress: CGFloat   // 0.0 -> 1.0 L->R clip sweep
    public let textBlurRadius: CGFloat       // 4.5 -> 0 entrance, 0 -> 9 exit
    public let textOpacity: Double
    public let textScaleX: CGFloat
    public let iconOpacity: Double           // fades in right after text begins (0.10-0.22s)
    public let iconScale: CGFloat
    public let iconCenterBlend: CGFloat      // 0 = left row slot, 1 = centered orb icon (0.14h)
    public let heightScale: CGFloat          // 1.0 full height -> 0.35 parked orb diameter ratio
    public let checkEmergeProgress: CGFloat  // 0 (hidden) -> 1 (fully detached + split)
    public let checkGlyphOpacity: Double     // dims to 0.60 when pressed, fades in ~0.4s into split
    public let mergeBridgeProgress: CGFloat  // 0 (detached/none) -> 1 (full liquid bridge)
    public let dropletCollapseProgress: CGFloat // 0 (full capsule) -> 1 (vanished droplet)
    public let parkedFlightProgress: CGFloat // 0 (settled pill) -> 1 (parked top-center orb)
    public let wakeProgress: CGFloat         // 0 -> 1 localized backdrop wave during appear
    public let ripples: [GlassPillRippleSample]

    public init(
        phase: GlassPillPhase,
        elapsed: TimeInterval,
        widthFraction: CGFloat,
        riseProgress: CGFloat,
        holdFloatOffsetY: CGFloat,
        pillOffsetX: CGFloat,
        pillOpacity: Double,
        textRevealProgress: CGFloat,
        textBlurRadius: CGFloat,
        textOpacity: Double,
        textScaleX: CGFloat,
        iconOpacity: Double,
        iconScale: CGFloat,
        iconCenterBlend: CGFloat = 0,
        heightScale: CGFloat = 1.0,
        checkEmergeProgress: CGFloat,
        checkGlyphOpacity: Double,
        mergeBridgeProgress: CGFloat,
        dropletCollapseProgress: CGFloat,
        parkedFlightProgress: CGFloat,
        wakeProgress: CGFloat,
        ripples: [GlassPillRippleSample]
    ) {
        self.phase = phase
        self.elapsed = elapsed
        self.widthFraction = widthFraction
        self.riseProgress = riseProgress
        self.holdFloatOffsetY = holdFloatOffsetY
        self.pillOffsetX = pillOffsetX
        self.pillOpacity = pillOpacity
        self.textRevealProgress = textRevealProgress
        self.textBlurRadius = textBlurRadius
        self.textOpacity = textOpacity
        self.textScaleX = textScaleX
        self.iconOpacity = iconOpacity
        self.iconScale = iconScale
        self.iconCenterBlend = iconCenterBlend
        self.heightScale = heightScale
        self.checkEmergeProgress = checkEmergeProgress
        self.checkGlyphOpacity = checkGlyphOpacity
        self.mergeBridgeProgress = mergeBridgeProgress
        self.dropletCollapseProgress = dropletCollapseProgress
        self.parkedFlightProgress = parkedFlightProgress
        self.wakeProgress = wakeProgress
        self.ripples = ripples
    }
}

// MARK: - Pure Deterministic Timeline Math

public struct GlassPillTimingConfig: Equatable, Sendable {
    public let riseDuration: TimeInterval
    public let unfoldDuration: TimeInterval
    public let splitDelay: TimeInterval
    public let splitDuration: TimeInterval
    public let holdConfirmDuration: TimeInterval
    public let confirmMergeWindow: TimeInterval
    public let confirmExitDuration: TimeInterval
    public let parkedExitDuration: TimeInterval
    public let enableHoldFloat: Bool

    public init(
        riseDuration: TimeInterval = GlassPillKinematics.defaultRiseDuration,
        unfoldDuration: TimeInterval = 0.20,
        splitDelay: TimeInterval = 0.15,
        splitDuration: TimeInterval = 0.55,
        holdConfirmDuration: TimeInterval = 0.55,
        confirmMergeWindow: TimeInterval = 0.10,
        confirmExitDuration: TimeInterval = 0.25,
        parkedExitDuration: TimeInterval = 0.60,
        enableHoldFloat: Bool = true
    ) {
        self.riseDuration = max(0.25, riseDuration)
        self.unfoldDuration = max(0.08, unfoldDuration)
        self.splitDelay = max(0.04, splitDelay)
        self.splitDuration = max(0.18, splitDuration)
        self.holdConfirmDuration = max(0.25, holdConfirmDuration)
        self.confirmMergeWindow = max(0.05, confirmMergeWindow)
        self.confirmExitDuration = max(0.15, confirmExitDuration)
        self.parkedExitDuration = max(0.25, parkedExitDuration)
        self.enableHoldFloat = enableHoldFloat
    }

    public static let standard = GlassPillTimingConfig()
    public static let referenceStoryboard = GlassPillTimingConfig(riseDuration: GlassPillKinematics.referenceRiseDuration)

    /// Compresses rise + split cleanly on short 1s/2s On-screen time settings while leaving standard timings intact.
    public static func resolved(forOnScreenDuration duration: TimeInterval) -> GlassPillTimingConfig {
        if duration <= 1.25 {
            return GlassPillTimingConfig(riseDuration: 0.35, unfoldDuration: 0.14, splitDelay: 0.04, splitDuration: 0.24)
        } else if duration <= 2.25 {
            return GlassPillTimingConfig(riseDuration: 0.62, unfoldDuration: 0.18, splitDelay: 0.08, splitDuration: 0.36)
        }
        return .standard
    }
}

public enum GlassPillKinematics {
    /// Daily default rise duration exposed as ONE constant (2.1s reserved for reference storyboard comparison).
    public static let defaultRiseDuration: TimeInterval = 1.2
    public static let referenceRiseDuration: TimeInterval = 2.1
    public static let parkedOrbLifetime: TimeInterval = 300.0
    public static let maxVisibleParkedOrbs: Int = 3
    public static let maxParkedOrbs: Int = 6
    public static let parkedOrbStackSpacing: CGFloat = 8.0
    public static let maxVisibleStackCount: Int = 3
    public static let stackStaggerDelay: TimeInterval = 0.15
    public static let stackCollapseSlideDuration: TimeInterval = 0.70

    public static func state(
        phase: GlassPillPhase,
        at date: Date,
        config: GlassPillTimingConfig = .standard,
        isHovered: Bool = false,
        isPressed: Bool = false,
        reduceMotion: Bool = false
    ) -> GlassPillFrameState {
        let elapsed: TimeInterval
        switch phase {
        case .hidden:
            elapsed = 0
        case .entering(let startedAt),
             .splitting(let startedAt),
             .holding(let startedAt),
             .confirmExiting(let startedAt),
             .parkedExiting(let startedAt):
            elapsed = max(0, date.timeIntervalSince(startedAt))
        }
        return frameState(
            phase: phase,
            elapsed: elapsed,
            config: config,
            isHovered: isHovered,
            isPressed: isPressed,
            reduceMotion: reduceMotion
        )
    }

    public static func frameState(
        phase: GlassPillPhase,
        elapsed rawElapsed: TimeInterval,
        config: GlassPillTimingConfig = .standard,
        isHovered: Bool = false,
        isPressed: Bool = false,
        reduceMotion: Bool = false
    ) -> GlassPillFrameState {
        let t = max(0, rawElapsed)

        if reduceMotion {
            return reduceMotionFrameState(phase: phase, elapsed: t, isPressed: isPressed)
        }

        switch phase {
        case .hidden:
            return GlassPillFrameState(
                phase: phase,
                elapsed: 0,
                widthFraction: 0.60,
                riseProgress: 0,
                holdFloatOffsetY: 0,
                pillOffsetX: 0,
                pillOpacity: 0,
                textRevealProgress: 0,
                textBlurRadius: 4.5,
                textOpacity: 0,
                textScaleX: 1.0,
                iconOpacity: 0,
                iconScale: 0.86,
                checkEmergeProgress: 0,
                checkGlyphOpacity: 0,
                mergeBridgeProgress: 0,
                dropletCollapseProgress: 0,
                parkedFlightProgress: 0,
                wakeProgress: 0,
                ripples: []
            )

        case .entering:
            // Entrance (0-0.2s): 60% -> 100% width unfold, L-to-R text blur-reveal, icon fade right after, lower-left ripples
            let unfoldU = clamp01(t / config.unfoldDuration)
            let widthFraction = 0.60 + 0.40 * easeOutCubic(unfoldU)
            let pillOpacity = clamp01(t / 0.05)

            let revealStart = config.unfoldDuration * 0.15 // ~0.03s
            let revealSpan = max(0.10, config.unfoldDuration * 0.90) // ~0.18s
            let revealU = clamp01((t - revealStart) / revealSpan)
            let textReveal = easeOutQuad(revealU)
            let textBlur = (1.0 - textReveal) * 4.5
            let textOpacity = 0.35 + 0.65 * easeOutQuad(clamp01((t - revealStart) / (revealSpan * 0.6)))

            let iconStart = config.unfoldDuration * 0.45 // ~0.09s
            let iconSpan = max(0.08, config.unfoldDuration * 0.60) // ~0.12s
            let iconU = easeOutCubic(clamp01((t - iconStart) / iconSpan))

            let riseU = clamp01(t / config.riseDuration)
            let riseProgress = referenceRiseCurve(u: riseU)

            let ripples = sampleRipples(elapsed: t)
            let wakeProgress = clamp01(t / 0.85)

            return GlassPillFrameState(
                phase: phase,
                elapsed: t,
                widthFraction: widthFraction,
                riseProgress: riseProgress,
                holdFloatOffsetY: 0,
                pillOffsetX: 0,
                pillOpacity: Double(pillOpacity),
                textRevealProgress: textReveal,
                textBlurRadius: textBlur,
                textOpacity: Double(textOpacity),
                textScaleX: 1.0,
                iconOpacity: Double(iconU),
                iconScale: 0.85 + 0.15 * iconU,
                checkEmergeProgress: 0,
                checkGlyphOpacity: 0,
                mergeBridgeProgress: 0,
                dropletCollapseProgress: 0,
                parkedFlightProgress: 0,
                wakeProgress: wakeProgress,
                ripples: ripples
            )

        case .splitting:
            let splitU = easeOutCubic(clamp01((t - config.splitDelay) / config.splitDuration))
            // Check glyph fades in cleanly starting ~0.4s into the split (u ~= 0.72)
            let glyphU = easeOutQuad(clamp01((t - config.splitDelay - config.splitDuration * 0.68) / (config.splitDuration * 0.32)))
            let shiftLeft = -0.585 * splitU // -(h + 0.17h)/2 in h units

            return GlassPillFrameState(
                phase: phase,
                elapsed: t,
                widthFraction: 1.0,
                riseProgress: 1.0,
                holdFloatOffsetY: 0,
                pillOffsetX: shiftLeft,
                pillOpacity: 1.0,
                textRevealProgress: 1.0,
                textBlurRadius: 0,
                textOpacity: 1.0,
                textScaleX: 1.0,
                iconOpacity: 1.0,
                iconScale: 1.0,
                checkEmergeProgress: splitU,
                checkGlyphOpacity: Double(glyphU) * (isPressed ? 0.60 : 1.0),
                mergeBridgeProgress: 0,
                dropletCollapseProgress: 0,
                parkedFlightProgress: 0,
                wakeProgress: 1.0,
                ripples: []
            )

        case .holding:
            let floatY: CGFloat
            if config.enableHoldFloat && !isHovered {
                let floatU = min(1.08, t / 2.0)
                floatY = -min(7.0, 6.5 * CGFloat(floatU))
            } else {
                floatY = 0
            }

            return GlassPillFrameState(
                phase: phase,
                elapsed: t,
                widthFraction: 1.0,
                riseProgress: 1.0,
                holdFloatOffsetY: floatY,
                pillOffsetX: -0.585,
                pillOpacity: 1.0,
                textRevealProgress: 1.0,
                textBlurRadius: 0,
                textOpacity: 1.0,
                textScaleX: 1.0,
                iconOpacity: 1.0,
                iconScale: 1.0,
                checkEmergeProgress: 1.0,
                checkGlyphOpacity: isPressed ? 0.60 : 1.0,
                mergeBridgeProgress: 0,
                dropletCollapseProgress: 0,
                parkedFlightProgress: 0,
                wakeProgress: 1.0,
                ripples: []
            )

        case .confirmExiting:
            let total = config.confirmExitDuration // 0.25s
            let mergeU = easeInOutQuad(clamp01(t / config.confirmMergeWindow)) // 0 -> 0.10s
            let collapseU = easeInQuad(clamp01((t - config.confirmMergeWindow * 0.65) / max(0.08, total - config.confirmMergeWindow * 0.65)))
            let textFadeU = clamp01((t - 0.04) / max(0.08, total - 0.07))
            let glyphOpacity = Double(max(0, 1.0 - clamp01(t / (config.confirmMergeWindow * 0.7)))) * (isPressed ? 0.60 : 1.0)
            let pillShift = -0.585 * (1.0 - mergeU)
            let checkEmerge = max(0, 1.0 - mergeU)
            let finalOpacity: Double = (t >= total)
                ? 0.0
                : Double(max(0, 1.0 - easeInCubic(clamp01((t - total * 0.55) / (total * 0.45)))))

            return GlassPillFrameState(
                phase: phase,
                elapsed: t,
                widthFraction: max(0.22, 1.0 - 0.78 * collapseU),
                riseProgress: 1.0,
                holdFloatOffsetY: 0,
                pillOffsetX: pillShift,
                pillOpacity: finalOpacity,
                textRevealProgress: 1.0,
                textBlurRadius: 9.0 * easeInQuad(textFadeU),
                textOpacity: Double(max(0, 1.0 - easeOutQuad(textFadeU))),
                textScaleX: max(0.76, 1.0 - 0.24 * textFadeU),
                iconOpacity: Double(max(0, 1.0 - easeInCubic(clamp01((t - 0.08) / max(0.08, total - 0.08))))),
                iconScale: max(0.50, 1.0 - 0.50 * collapseU),
                checkEmergeProgress: checkEmerge,
                checkGlyphOpacity: glyphOpacity,
                mergeBridgeProgress: sin(mergeU * .pi * 0.5),
                dropletCollapseProgress: collapseU,
                parkedFlightProgress: 0,
                wakeProgress: 1.0,
                ripples: []
            )

        case .parkedExiting:
            let total = config.parkedExitDuration // 0.60s
            let mergeU = easeInOutQuad(clamp01(t / 0.14))
            let shrinkU = easeInOutCubic(clamp01((t - 0.10) / max(0.15, total * 0.56)))
            let flightU = easeInOutCubic(clamp01((t - 0.12) / max(0.15, total - 0.12)))
            let textBlurU = clamp01((t - 0.03) / 0.15)
            let glyphOpacity = Double(max(0, 1.0 - clamp01(t / 0.09)))
            let centerBlend = easeOutCubic(clamp01((t - 0.06) / 0.18))
            // Capsule shrinks down from 1.00h height -> 0.35h orb diameter and 0.21h icon -> 0.14h icon (~0.667x)
            let hScale = 1.0 - 0.65 * shrinkU
            let iScale = 1.0 - 0.333 * shrinkU

            return GlassPillFrameState(
                phase: phase,
                elapsed: t,
                widthFraction: max(0.105, 1.0 - 0.895 * shrinkU),
                riseProgress: 1.0,
                holdFloatOffsetY: 0,
                pillOffsetX: -0.585 * (1.0 - mergeU),
                pillOpacity: 1.0,
                textRevealProgress: 1.0,
                textBlurRadius: 8.5 * easeInQuad(textBlurU),
                textOpacity: Double(max(0, 1.0 - easeOutQuad(textBlurU))),
                textScaleX: max(0.80, 1.0 - 0.20 * textBlurU),
                iconOpacity: 1.0,
                iconScale: iScale,
                iconCenterBlend: centerBlend,
                heightScale: hScale,
                checkEmergeProgress: max(0, 1.0 - mergeU),
                checkGlyphOpacity: glyphOpacity,
                mergeBridgeProgress: flightU < 0.30 ? sin(mergeU * .pi * 0.5) : 0,
                dropletCollapseProgress: 0,
                parkedFlightProgress: flightU,
                wakeProgress: 1.0,
                ripples: []
            )
        }
    }

    /// Quadratic Bezier flight interpolation from bottom/configured pill center to top-center Parked Orb dock.
    public static func parkedFlightPoint(from start: CGPoint, to end: CGPoint, progress rawU: CGFloat) -> CGPoint {
        let u = clamp01(rawU)
        let inv = 1.0 - u
        let midX = (start.x + end.x) * 0.5
        let ctrlX = midX + (end.x - start.x) * 0.12
        let ctrlY = min(start.y, end.y) + abs(end.y - start.y) * 0.62
        let x = inv * inv * start.x + 2.0 * inv * u * ctrlX + u * u * end.x
        let y = inv * inv * start.y + 2.0 * inv * u * ctrlY + u * u * end.y
        return CGPoint(x: x, y: y)
    }

    /// Center-to-center vertical slot offset for the selected style centered cleanly around `0`.
    public static func stackRowOffsetY(index: Int, count: Int, geometry: GlassPillGeometry) -> CGFloat {
        guard count > 1 else { return 0 }
        return (CGFloat(index) - CGFloat(count - 1) * 0.5) * geometry.stackPitch
    }

    /// Staggered entrance elapsed time (`0.15s` delay per stacked row).
    public static func stackRowStaggerElapsed(globalElapsed: TimeInterval, rowIndex: Int) -> TimeInterval {
        max(0, globalElapsed - Double(max(0, rowIndex)) * stackStaggerDelay)
    }

    /// Survivor recenter slide offset (`~0.85h` over `0.70s` ease-out when a stacked pill leaves).
    public static func stackSurvivorSlideOffsetY(
        fromDeltaY deltaY: CGFloat,
        elapsed: TimeInterval,
        duration: TimeInterval = stackCollapseSlideDuration,
        reduceMotion: Bool = false
    ) -> CGFloat {
        guard !reduceMotion, abs(deltaY) > 0.01 else { return 0 }
        let u = clamp01(elapsed / max(0.10, duration))
        return deltaY * (1.0 - easeOutCubic(u))
    }

    /// Aggregate settled height required for `count` visible rows at the selected pitch.
    public static func settledStackContentHeight(visibleCount: Int, geometry: GlassPillGeometry) -> CGFloat {
        let clamped = max(1, min(maxVisibleStackCount, visibleCount))
        let height = geometry.h
        return height + CGFloat(clamped - 1) * geometry.stackPitch + IrisDesign.Space.regular
    }

    /// Analytic critically damped / ease-out curve matching the reference storyboard timestamps:
    /// u = 0.19 (0.4s / 2.1s) -> ~0.50, u = 0.57 (1.2s / 2.1s) -> ~0.90, u = 1.00 -> 1.00.
    public static func referenceRiseCurve(u rawU: CGFloat) -> CGFloat {
        let u = clamp01(rawU)
        guard u > 0 else { return 0 }
        guard u < 1 else { return 1 }
        func rawVal(_ x: CGFloat) -> CGFloat {
            1.0 - exp(-4.15 * x) * (1.0 + 0.35 * x)
        }
        return clamp01(rawVal(u) / rawVal(1.0))
    }

    private static func reduceMotionFrameState(
        phase: GlassPillPhase,
        elapsed t: TimeInterval,
        isPressed: Bool
    ) -> GlassPillFrameState {
        let fadeIn = Double(clamp01(t / 0.18))
        let fadeOut: Double
        let opacity: Double
        switch phase {
        case .hidden:
            opacity = 0
        case .entering:
            opacity = fadeIn
        case .splitting, .holding:
            opacity = 1.0
        case .confirmExiting, .parkedExiting:
            fadeOut = 1.0 - Double(clamp01(t / 0.18))
            opacity = max(0, fadeOut)
        }
        return GlassPillFrameState(
            phase: phase,
            elapsed: t,
            widthFraction: 1.0,
            riseProgress: 1.0,
            holdFloatOffsetY: 0,
            pillOffsetX: -0.585,
            pillOpacity: opacity,
            textRevealProgress: 1.0,
            textBlurRadius: 0,
            textOpacity: opacity,
            textScaleX: 1.0,
            iconOpacity: opacity,
            iconScale: 1.0,
            checkEmergeProgress: 1.0,
            checkGlyphOpacity: opacity * (isPressed ? 0.60 : 1.0),
            mergeBridgeProgress: 0,
            dropletCollapseProgress: 0,
            parkedFlightProgress: 0,
            wakeProgress: 0,
            ripples: []
        )
    }

    private static func sampleRipples(elapsed t: TimeInterval) -> [GlassPillRippleSample] {
        let offsets: [(start: TimeInterval, duration: TimeInterval)] = [
            (0.00, 0.56),
            (0.09, 0.64),
            (0.18, 0.72)
        ]
        return offsets.compactMap { start, duration in
            let local = (t - start) / duration
            guard local >= 0, local <= 1 else { return nil }
            let u = easeOutQuad(CGFloat(local))
            let opacity = 0.24 * Double(1.0 - u)
            return GlassPillRippleSample(progress: u, opacity: opacity)
        }
    }

    public static func clamp01(_ x: CGFloat) -> CGFloat {
        min(max(x, 0), 1)
    }

    public static func clamp01(_ x: Double) -> CGFloat {
        CGFloat(min(max(x, 0), 1))
    }

    public static func easeOutQuad(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        return 1.0 - (1.0 - u) * (1.0 - u)
    }

    public static func easeInQuad(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        return u * u
    }

    public static func easeOutCubic(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        let inv = 1.0 - u
        return 1.0 - inv * inv * inv
    }

    public static func easeInCubic(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        return u * u * u
    }

    public static func easeInOutQuad(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        return u < 0.5 ? (2.0 * u * u) : (1.0 - pow(-2.0 * u + 2.0, 2.0) / 2.0)
    }

    public static func easeInOutCubic(_ x: CGFloat) -> CGFloat {
        let u = clamp01(x)
        return u < 0.5 ? (4.0 * u * u * u) : (1.0 - pow(-2.0 * u + 2.0, 3.0) / 2.0)
    }
}

// MARK: - Single-Clock Playback Controller (Zero CPU When Idle/Hidden/Hovered)

public final class GlassPillClockController: ObservableObject {
    @Published public private(set) var phase: GlassPillPhase = .hidden
    @Published public var isPausedByHover: Bool = false
    @Published public var isWindowHidden: Bool = false

    private var phaseAdvanceWork: DispatchWorkItem?
    private var stackTransitionWork: DispatchWorkItem?
    private var lastConfig: GlassPillTimingConfig = .standard
    private var lastReduceMotion: Bool = false
    private var lastReduceTransparency: Bool = false
    private var hasCompletedFloatWindow: Bool = false
    @Published public private(set) var hasActiveStackTransition: Bool = false
    private var floatStopWork: DispatchWorkItem?
    private var appearanceStartedAt: Date = Date()

    deinit {
        stopAll()
    }

    public func prismaticAngleDegrees(at date: Date, reduceMotion: Bool, reduceTransparency: Bool) -> Double {
        guard !reduceMotion, !reduceTransparency, !isWindowHidden, phase != .hidden else {
            return 0
        }
        let elapsed = max(0, date.timeIntervalSince(appearanceStartedAt))
        return (elapsed * 28.0).truncatingRemainder(dividingBy: 360.0)
    }

    public var isAmbientRimOnly: Bool {
        guard !isWindowHidden else { return false }
        if hasActiveStackTransition { return false }
        if case .holding = phase {
            return !lastReduceMotion && !lastReduceTransparency && (!lastConfig.enableHoldFloat || hasCompletedFloatWindow || isPausedByHover)
        }
        return false
    }

    public var isTimelineActive: Bool {
        guard !isWindowHidden else { return false }
        if hasActiveStackTransition { return true }
        switch phase {
        case .hidden:
            return false
        case .entering, .splitting, .confirmExiting, .parkedExiting:
            return true
        case .holding:
            if !lastReduceMotion && !lastReduceTransparency {
                return true
            }
            return !lastReduceMotion && lastConfig.enableHoldFloat && !isPausedByHover && !hasCompletedFloatWindow
        }
    }

    public func startEntrance(
        config: GlassPillTimingConfig,
        reduceMotion: Bool,
        reduceTransparency: Bool = false,
        autoAdvanceToSplit: Bool = true,
        stackCount: Int = 1
    ) {
        cancelTimers()
        lastConfig = config
        lastReduceMotion = reduceMotion
        lastReduceTransparency = reduceTransparency
        isPausedByHover = false
        isWindowHidden = false
        hasCompletedFloatWindow = false
        appearanceStartedAt = Date()
        phase = .entering(startedAt: appearanceStartedAt)

        guard autoAdvanceToSplit else { return }

        let staggerDelay = Double(max(0, min(GlassPillKinematics.maxVisibleStackCount, stackCount) - 1)) * GlassPillKinematics.stackStaggerDelay
        let riseDone = (reduceMotion ? 0.18 : config.riseDuration) + staggerDelay
        let advanceWork = DispatchWorkItem { [weak self] in
            if stackCount <= 1 {
                self?.beginSplit()
            } else {
                self?.enterHold()
            }
        }
        phaseAdvanceWork = advanceWork
        DispatchQueue.main.asyncAfter(deadline: .now() + riseDone, execute: advanceWork)
    }

    public func beginStackTransitionWindow(duration: TimeInterval = GlassPillKinematics.stackCollapseSlideDuration + 0.05) {
        stackTransitionWork?.cancel()
        hasActiveStackTransition = true
        let work = DispatchWorkItem { [weak self] in
            self?.hasActiveStackTransition = false
        }
        stackTransitionWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    public func beginSplit() {
        cancelTimers()
        phase = .splitting(startedAt: Date())

        let splitTotal = lastReduceMotion ? 0.05 : (lastConfig.splitDelay + lastConfig.splitDuration)
        let holdWork = DispatchWorkItem { [weak self] in
            self?.enterHold()
        }
        phaseAdvanceWork = holdWork
        DispatchQueue.main.asyncAfter(deadline: .now() + splitTotal, execute: holdWork)
    }

    public func enterHold() {
        cancelTimers()
        hasCompletedFloatWindow = false
        phase = .holding(startedAt: Date())

        if !lastReduceMotion && lastConfig.enableHoldFloat {
            let stopWork = DispatchWorkItem { [weak self] in
                self?.hasCompletedFloatWindow = true
                self?.objectWillChange.send()
            }
            floatStopWork = stopWork
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: stopWork)
        }
    }

    public func beginConfirmExit(completion: @escaping () -> Void) {
        cancelTimers()
        phase = .confirmExiting(startedAt: Date())
        let wait = lastReduceMotion ? 0.18 : lastConfig.confirmExitDuration
        let doneWork = DispatchWorkItem { [weak self] in
            self?.phase = .hidden
            completion()
        }
        phaseAdvanceWork = doneWork
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: doneWork)
    }

    public func beginParkedExit(completion: @escaping () -> Void) {
        cancelTimers()
        phase = .parkedExiting(startedAt: Date())
        let wait = lastReduceMotion ? 0.18 : lastConfig.parkedExitDuration
        let doneWork = DispatchWorkItem { [weak self] in
            self?.phase = .hidden
            completion()
        }
        phaseAdvanceWork = doneWork
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: doneWork)
    }

    public func stopAll() {
        cancelTimers()
        phase = .hidden
    }

    private func cancelTimers() {
        phaseAdvanceWork?.cancel()
        phaseAdvanceWork = nil
        floatStopWork?.cancel()
        floatStopWork = nil
        stackTransitionWork?.cancel()
        stackTransitionWork = nil
        hasActiveStackTransition = false
    }
}
