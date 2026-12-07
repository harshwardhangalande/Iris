import AppKit
import SwiftUI

// MARK: - Unified macOS 13+ Parametric Metaball Shape (Smooth C1 Pill <-> Check Circle Liquid Union)
struct PillMetaballShape: InsettableShape {
    var pillWidth: CGFloat
    var pillHeight: CGFloat
    var pillCenterOffsetX: CGFloat
    var circleCenterOffsetX: CGFloat
    var circleRadius: CGFloat
    var waistPinch: CGFloat
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r1 = max(1.5, pillHeight * 0.5 - insetAmount)
        let w = max(r1 * 2.0, pillWidth - insetAmount * 2.0)
        let r2 = max(1.5, min(r1, circleRadius - insetAmount))
        let midY = rect.midY
        let cLeft = rect.midX + pillCenterOffsetX - w * 0.5 + r1
        let cRight = rect.midX + pillCenterOffsetX + w * 0.5 - r1
        let cCircle = rect.midX + circleCenterOffsetX

        let segments = 18
        if cCircle <= cRight + 0.75 {
            path.move(to: CGPoint(x: cLeft, y: midY + r1))
            appendArcPoints(to: &path, center: CGPoint(x: cLeft, y: midY), radius: r1, startAngle: .pi * 0.5, segments: segments)
            path.addLine(to: CGPoint(x: cRight, y: midY - r1))
            appendArcPoints(to: &path, center: CGPoint(x: cRight, y: midY), radius: r1, startAngle: -.pi * 0.5, segments: segments)
            path.closeSubpath()
            return path
        }

        let lerp = { (a: CGFloat, b: CGFloat, t: CGFloat) -> CGFloat in a + (b - a) * t }
        let clampedPinch = min(max(waistPinch, 0), 1)
        let waistX = (cRight + cCircle) * 0.5
        let rWaist = max(r2 * 0.42, min(r1, r2) * (1.0 - 0.54 * clampedPinch))

        path.move(to: CGPoint(x: cLeft, y: midY + r1))
        appendArcPoints(to: &path, center: CGPoint(x: cLeft, y: midY), radius: r1, startAngle: .pi * 0.5, segments: segments)
        path.addLine(to: CGPoint(x: cRight, y: midY - r1))

        // C1 continuous concave top metaball fillet
        path.addCurve(
            to: CGPoint(x: waistX, y: midY - rWaist),
            control1: CGPoint(x: lerp(cRight, waistX, 0.52), y: midY - r1),
            control2: CGPoint(x: lerp(cRight, waistX, 0.48), y: midY - rWaist)
        )
        path.addCurve(
            to: CGPoint(x: cCircle, y: midY - r2),
            control1: CGPoint(x: lerp(waistX, cCircle, 0.52), y: midY - rWaist),
            control2: CGPoint(x: lerp(waistX, cCircle, 0.48), y: midY - r2)
        )

        // Right semicircle of merging check button
        appendArcPoints(to: &path, center: CGPoint(x: cCircle, y: midY), radius: r2, startAngle: -.pi * 0.5, segments: segments)

        // C1 continuous concave bottom metaball fillet
        path.addCurve(
            to: CGPoint(x: waistX, y: midY + rWaist),
            control1: CGPoint(x: lerp(cCircle, waistX, 0.52), y: midY + r2),
            control2: CGPoint(x: lerp(cCircle, waistX, 0.48), y: midY + rWaist)
        )
        path.addCurve(
            to: CGPoint(x: cRight, y: midY + r1),
            control1: CGPoint(x: lerp(waistX, cRight, 0.52), y: midY + rWaist),
            control2: CGPoint(x: lerp(waistX, cRight, 0.48), y: midY + r1)
        )

        path.addLine(to: CGPoint(x: cLeft, y: midY + r1))
        path.closeSubpath()
        return path
    }

    private func appendArcPoints(
        to path: inout Path,
        center: CGPoint,
        radius: CGFloat,
        startAngle: CGFloat,
        segments: Int
    ) {
        for i in 1...segments {
            let theta: CGFloat = startAngle + (.pi * CGFloat(i) / CGFloat(segments))
            path.addLine(to: CGPoint(
                x: center.x + radius * CoreGraphics.cos(theta),
                y: center.y + radius * CoreGraphics.sin(theta)
            ))
        }
    }
}

// MARK: - macOS 13-25 Liquid Bridge Shape During Pill <-> Check Circle Morph
struct PillDropletBridgeShape: Shape {
    var progress: CGFloat // 0 = joined, 1 = detached

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let pinch = max(0, 1.0 - progress * 1.45)
        guard pinch > 0.02, rect.width > 1, rect.height > 1 else { return path }

        let midY = rect.midY
        let halfEdgeHeight = (rect.height * 0.34) * pinch
        let waistHalfHeight = (rect.height * 0.14) * pinch * pinch

        path.move(to: CGPoint(x: rect.minX, y: midY - halfEdgeHeight))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY - halfEdgeHeight),
            control: CGPoint(x: rect.midX, y: midY - waistHalfHeight)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: midY + halfEdgeHeight))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: midY + halfEdgeHeight),
            control: CGPoint(x: rect.midX, y: midY + waistHalfHeight)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Smoky Dark Liquid Glass Tokens (Preserved Public Test Compatibility Wrapper)
struct GlassPillStyleTokens {
    static let darkSmokyTint = RGBAColorSpec(0.14, 0.155, 0.195, 0.82)
    static let darkSolidFallback = Color(.sRGB, red: 0.14, green: 0.155, blue: 0.195, opacity: 1.0)
    static let warmRoseGlow = Color(.sRGB, red: 0.94, green: 0.40, blue: 0.56, opacity: 0.25)
    static let lightSolidFallback = Color(nsColor: .windowBackgroundColor)

    static func foregroundInk(colorScheme: ColorScheme, reduceTransparency: Bool, increaseContrast: Bool) -> Color {
        if reduceTransparency && colorScheme == .light {
            return increaseContrast ? Color.black : Color(.sRGB, red: 0.08, green: 0.10, blue: 0.14, opacity: 1.0)
        }
        return Color.white
    }

    static func pillBorderColor(colorScheme: ColorScheme, reduceTransparency: Bool, increaseContrast: Bool) -> Color {
        if increaseContrast {
            return (reduceTransparency && colorScheme == .light)
                ? Color.black.opacity(0.60)
                : Color.white.opacity(0.62)
        }
        if reduceTransparency && colorScheme == .light {
            return Color.black.opacity(0.18)
        }
        return Color.white.opacity(colorScheme == .light ? 0.26 : 0.18)
    }
}

// MARK: - Deterministic Shared Glass Pill Renderer (Shared Across Live Overlay & Storyboard Previews)

public struct GlassPillSurfaceView: View {
    let item: WellnessReminderItem
    let frameState: GlassPillFrameState
    let geometry: GlassPillGeometry
    let palette: GlassPillPalette
    let fullPillWidth: CGFloat
    var fullPillHeight: CGFloat? = nil
    let riseTravelDistance: CGFloat
    let holdToConfirm: Bool
    let holdProgress: Double
    let isConfirmPressed: Bool
    let isConfirmHovered: Bool
    let reduceMotion: Bool
    let reduceTransparency: Bool
    let increaseContrast: Bool
    let usesNativeGlass: Bool
    let glassNamespace: Namespace.ID
    let stepBadge: String?
    var prismaticAngleDegrees: Double = 0
    let onPillTap: () -> Void
    let onCheckTap: () -> Void
    let onCheckPressChanged: (Bool) -> Void

    public var body: some View {
        let baseH = max(geometry.h, fullPillHeight ?? geometry.h)
        let orbShrinkT = max(0, min(1, (1.0 - frameState.heightScale) / 0.65))
        let scaledH = baseH + (geometry.parkedOrbDiameter - baseH) * orbShrinkT
        let currentWidth = max(scaledH, fullPillWidth * frameState.widthFraction)
        let collapsedScale = max(0.14, 1.0 - frameState.dropletCollapseProgress * 0.86)
        let activeScaleY = max(0.16, 1.0 - frameState.dropletCollapseProgress * 0.82)
        let pillCenterX = frameState.pillOffsetX * geometry.h
        let detachedOffset = (fullPillWidth * 0.5) + geometry.checkGap + (geometry.checkDiameter * 0.5) + pillCenterX
        let mergedOffset = pillCenterX + (currentWidth * 0.5) - (geometry.checkDiameter * 0.35)
        let checkCenterX = mergedOffset + (detachedOffset - mergedOffset) * frameState.checkEmergeProgress
        let verticalOffset = (1.0 - frameState.riseProgress) * riseTravelDistance + frameState.holdFloatOffsetY

        // Split emergence liquid neck during early 0-42% of button split when native glass is unavailable
        let splitNeckProgress: CGFloat = (!usesNativeGlass && frameState.checkEmergeProgress > 0.02 && frameState.checkEmergeProgress < 0.48)
            ? CGFloat(frameState.checkEmergeProgress / 0.48)
            : 1.0
        let activeNeckProgress = min(splitNeckProgress, frameState.mergeBridgeProgress > 0.01 ? (1.0 - frameState.mergeBridgeProgress) : 1.0)

        ZStack {
            // Faint lower-left expanding ripple rings during entrance (0-0.82s)
            if !reduceMotion && !frameState.ripples.isEmpty {
                ForEach(Array(frameState.ripples.enumerated()), id: \.offset) { _, sample in
                    Ellipse()
                        .stroke(palette.rippleColor.opacity(sample.opacity), lineWidth: max(0.75, 1.15 * geometry.scaleFactor))
                        .frame(
                            width: currentWidth * (0.44 + 0.54 * sample.progress),
                            height: baseH * (0.55 + 1.25 * sample.progress)
                        )
                        .offset(
                            x: pillCenterX - (currentWidth * 0.26) - (sample.progress * 10 * geometry.scaleFactor),
                            y: (baseH * 0.28) + (sample.progress * 14 * geometry.scaleFactor)
                        )
                        .allowsHitTesting(false)
                }
            }

            if !usesNativeGlass && activeNeckProgress < 0.96 && frameState.checkEmergeProgress > 0.02 {
                let bridgeCenterX = (pillCenterX + currentWidth * 0.5 + checkCenterX) * 0.5
                PillDropletBridgeShape(progress: activeNeckProgress)
                    .fill(palette.pillBodyColor)
                    .frame(width: max(12, geometry.checkGap + geometry.checkDiameter * 0.55), height: scaledH * 0.82)
                    .offset(x: bridgeCenterX)
                    .allowsHitTesting(false)
            }

            morphableLayer(
                h: scaledH,
                currentWidth: currentWidth,
                pillCenterX: pillCenterX,
                checkCenterX: checkCenterX,
                collapsedScale: collapsedScale,
                activeScaleY: activeScaleY
            )
        }
        .offset(y: verticalOffset)
        .opacity(frameState.pillOpacity)
    }

    @ViewBuilder
    private func morphableLayer(
        h: CGFloat,
        currentWidth: CGFloat,
        pillCenterX: CGFloat,
        checkCenterX: CGFloat,
        collapsedScale: CGFloat,
        activeScaleY: CGFloat
    ) -> some View {
        let isMergingMetaball = !usesNativeGlass && !reduceMotion && frameState.mergeBridgeProgress > 0.02
        if isMergingMetaball {
            let scaledH = max(6.0, h * activeScaleY)
            let scaledPillW = max(scaledH, currentWidth * collapsedScale)
            let checkRadius = (geometry.checkDiameter * 0.5) * max(0.30, 1.0 - frameState.dropletCollapseProgress * 0.72)
            let metaballShape = PillMetaballShape(
                pillWidth: scaledPillW,
                pillHeight: scaledH,
                pillCenterOffsetX: pillCenterX,
                circleCenterOffsetX: checkCenterX,
                circleRadius: checkRadius,
                waistPinch: max(0.05, 1.0 - frameState.dropletCollapseProgress * 1.25)
            )
            let totalCanvasW = fullPillWidth + geometry.checkGap + geometry.checkDiameter + 24

            ZStack {
                opticalSurfaceShell(
                    in: metaballShape,
                    cornerRadius: scaledH * 0.5,
                    glowWidth: scaledPillW,
                    glowHeight: scaledH,
                    skipBehindWindowBlur: false
                )
                .frame(width: totalCanvasW, height: scaledH)

                pillLabelRow(width: scaledPillW, height: scaledH)
                    .offset(x: pillCenterX)

                if frameState.checkGlyphOpacity > 0.02 {
                    checkGlyphPathView()
                        .opacity(frameState.checkGlyphOpacity * (isConfirmPressed ? 0.60 : 1.0))
                        .scaleEffect(max(0.4, 1.0 - frameState.dropletCollapseProgress * 0.6))
                        .offset(x: checkCenterX)
                }
            }
            .shadow(color: Color.black.opacity(palette.usesDarkGlassSurface ? 0.30 : 0.14), radius: 9 * geometry.scaleFactor, x: 0, y: 3.5 * geometry.scaleFactor)
            .allowsHitTesting(false)
        } else {
            let opticalLayer = ZStack {
                pillCapsuleBody(width: currentWidth, height: h, rimFade: 1.0)
                    .scaleEffect(x: collapsedScale, y: activeScaleY, anchor: .center)
                    .offset(x: pillCenterX)

                if frameState.checkEmergeProgress > 0.01 && frameState.dropletCollapseProgress < 0.72 {
                    checkButtonView(diameter: geometry.checkDiameter, rimFade: 1.0)
                        .scaleEffect(
                            max(0.28, frameState.checkEmergeProgress)
                                * (isConfirmPressed ? 0.94 : (isConfirmHovered ? 1.03 : 1.0))
                                * (1.0 - frameState.dropletCollapseProgress * 0.65)
                        )
                        .opacity(min(1.0, Double(frameState.checkEmergeProgress) * 1.4))
                        .offset(x: checkCenterX)
                }
            }

            #if compiler(>=6.2)
            if #available(macOS 26.0, *), usesNativeGlass, !reduceTransparency {
                // Native macOS 26+ Liquid Glass container drives pill <-> button split and merge-into-droplet morphing via layout spacing.
                let showCheck = frameState.checkEmergeProgress > 0.01 && frameState.dropletCollapseProgress < 0.72
                let checkScale = max(0.28, frameState.checkEmergeProgress)
                    * (isConfirmPressed ? 0.94 : (isConfirmHovered ? 1.03 : 1.0))
                    * (1.0 - frameState.dropletCollapseProgress * 0.65)
                let bridgeFactor = max(
                    frameState.mergeBridgeProgress,
                    (showCheck && frameState.checkEmergeProgress < 0.78) ? (1.0 - frameState.checkEmergeProgress / 0.78) : 0
                )
                let nativeContainerSpacing = geometry.checkGap * (0.40 + 2.40 * bridgeFactor)
                let hstackGap = showCheck
                    ? (geometry.checkGap - (1.0 - frameState.checkEmergeProgress) * (geometry.checkGap + geometry.checkDiameter))
                    : 0
                let rimBridgeFade = Double(max(0, 1.0 - bridgeFactor * 2.2))

                GlassEffectContainer(spacing: nativeContainerSpacing) {
                    HStack(spacing: hstackGap) {
                        pillCapsuleBody(width: currentWidth * collapsedScale, height: max(6.0, h * activeScaleY), rimFade: rimBridgeFade)

                        if showCheck {
                            checkButtonView(diameter: geometry.checkDiameter, rimFade: rimBridgeFade)
                                .scaleEffect(checkScale)
                                .opacity(min(1.0, Double(frameState.checkEmergeProgress) * 1.4))
                        }
                    }
                }
            } else {
                opticalLayer
            }
            #else
            opticalLayer
            #endif
        }
    }

    @ViewBuilder
    private func pillLabelRow(width: CGFloat, height: CGFloat) -> some View {
        let iconVisualSize = max(12.5, geometry.iconWidth * 1.15)
        let parkedIconSize = geometry.parkedOrbIconWidth
        let activeIconSize = iconVisualSize + (parkedIconSize - iconVisualSize) * frameState.iconCenterBlend

        if frameState.iconCenterBlend > 0.35 {
            WellnessReminderGlyphView(kind: item.kind, size: activeIconSize, tintColor: palette.textInk)
                .shadow(color: palette.innerGlowSecondaryColor.opacity(0.75), radius: 3.5 * geometry.scaleFactor, x: 0, y: 0)
                .frame(width: activeIconSize, height: activeIconSize)
                .scaleEffect(frameState.iconScale)
                .opacity(frameState.iconOpacity)
                .frame(width: width, height: height, alignment: .center)
                .clipShape(Capsule(style: .continuous))
        } else {
            let needsMask = !reduceMotion && frameState.textRevealProgress < 0.999
            let textView = Text(item.title)
                .font(.system(size: geometry.textFontSize, weight: .semibold))
                .foregroundColor(palette.textInk)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .blur(radius: reduceMotion ? 0 : frameState.textBlurRadius)
                .scaleEffect(x: frameState.textScaleX, y: 1.0, anchor: .center)
                .opacity(frameState.textOpacity)

            HStack(spacing: geometry.iconToTextGap) {
                WellnessReminderGlyphView(kind: item.kind, size: iconVisualSize, tintColor: palette.textInk)
                    .shadow(color: palette.innerGlowSecondaryColor.opacity(0.65), radius: 3.5 * geometry.scaleFactor, x: 0, y: 0)
                    .frame(width: geometry.iconWidth, height: iconVisualSize)
                    .scaleEffect(frameState.iconScale)
                    .opacity(frameState.iconOpacity)

                if needsMask {
                    textView.mask(
                        GeometryReader { geo in
                            let reveal = frameState.textRevealProgress
                            LinearGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: min(1.0, reveal)),
                                    .init(color: .clear, location: min(1.0, reveal + 0.14))
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width, height: geo.size.height)
                        }
                    )
                } else {
                    textView
                }

                if let stepBadge {
                    Text(stepBadge)
                        .font(.system(size: max(9, geometry.textFontSize * 0.78), weight: .bold, design: .rounded))
                        .foregroundColor(palette.textInk.opacity(0.74))
                        .padding(.horizontal, max(5, 6 * geometry.scaleFactor))
                        .padding(.vertical, 2)
                        .background(Capsule().fill(palette.textInk.opacity(0.14)))
                }
            }
            .padding(.horizontal, geometry.sidePadding)
            .frame(width: width, height: height, alignment: .center)
            .clipShape(Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
        }
    }

    @ViewBuilder
    private func pillCapsuleBody(width: CGFloat, height: CGFloat, rimFade: Double) -> some View {
        let cornerRadius = height * 0.5
        let spec = WellnessPopupCategorySpec.forKind(item.kind)

        let clickablePill = Button(action: onPillTap) {
            ZStack {
                if !reduceTransparency {
                    Capsule(style: .continuous)
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: palette.innerGlowSecondaryColor, location: 0.0),
                                    .init(color: palette.innerGlowColor, location: 0.45),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: UnitPoint(x: 0.44, y: 0.80),
                                startRadius: 2,
                                endRadius: max(width * 0.46, height * 1.0)
                            )
                        )
                        .allowsHitTesting(false)
                }

                pillLabelRow(width: width, height: height)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(spec.categoryLabel): \(item.title)")
        .accessibilityHint(holdToConfirm ? "Hold the confirm button to complete, or press Return" : "Click to confirm or swipe right to dismiss")

        let opticalFallbackPill = clickablePill
            .background(
                opticalSurfaceShell(
                    in: Capsule(style: .continuous),
                    cornerRadius: cornerRadius,
                    glowWidth: width,
                    glowHeight: height,
                    skipBehindWindowBlur: false
                )
            )
            .shadow(color: Color.black.opacity(palette.usesDarkGlassSurface ? 0.28 : 0.14), radius: 8 * geometry.scaleFactor, x: 0, y: 3 * geometry.scaleFactor)

        #if compiler(>=6.2)
        if #available(macOS 26.0, *), usesNativeGlass, !reduceTransparency {
            clickablePill
                .overlay(
                    rimOverlay(in: Capsule(style: .continuous))
                        .opacity(rimFade)
                        .allowsHitTesting(false)
                )
                .glassEffect(.clear.tint(palette.liquidGlassTint).interactive(), in: .capsule)
                .glassEffectID("glass_pill_main_\(item.id.uuidString)", in: glassNamespace)
                .glassEffectTransition(.matchedGeometry)
                .shadow(color: Color.black.opacity(0.16), radius: 7 * geometry.scaleFactor, x: 0, y: 2.5 * geometry.scaleFactor)
        } else {
            opticalFallbackPill
        }
        #else
        opticalFallbackPill
        #endif
    }

    @ViewBuilder
    private func rimOverlay<S: InsettableShape>(in shape: S) -> some View {
        let hairlineWidth: CGFloat = increaseContrast ? 1.45 : 0.85
        let prismaticWidth: CGFloat = increaseContrast ? 1.75 : 1.15

        ZStack {
            if !reduceTransparency {
                shape.strokeBorder(
                    AngularGradient(
                        colors: palette.prismaticColors,
                        center: .center,
                        angle: .degrees(prismaticAngleDegrees)
                    ),
                    lineWidth: prismaticWidth
                )
            }

            shape.strokeBorder(
                LinearGradient(
                    colors: [palette.topSpecularRimColor, palette.topSpecularRimColor.opacity(0.08), palette.lowerLavenderRimColor],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: hairlineWidth
            )
        }
    }

    @ViewBuilder
    private func opticalSurfaceShell<S: InsettableShape>(
        in shape: S,
        cornerRadius: CGFloat,
        glowWidth: CGFloat,
        glowHeight: CGFloat,
        skipBehindWindowBlur: Bool
    ) -> some View {
        ZStack {
            if !reduceTransparency && !skipBehindWindowBlur {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: cornerRadius, alpha: 1.0)
                    .clipShape(shape)
            }

            shape.fill(palette.pillBodyColor)

            if !reduceTransparency {
                shape.fill(
                    RadialGradient(
                        stops: [
                            .init(color: palette.innerGlowSecondaryColor, location: 0.0),
                            .init(color: palette.innerGlowColor, location: 0.45),
                            .init(color: .clear, location: 1.0)
                        ],
                        center: UnitPoint(x: 0.44, y: 0.78),
                        startRadius: 2,
                        endRadius: max(glowWidth * 0.48, glowHeight * 1.1)
                    )
                )
            }

            rimOverlay(in: shape)
        }
        .allowsHitTesting(false)
    }

    private func checkGlyphPathView() -> some View {
        Path { p in
            let w = geometry.checkGlyphWidth
            let ch = w * 0.78
            p.move(to: CGPoint(x: w * 0.08, y: ch * 0.54))
            p.addLine(to: CGPoint(x: w * 0.39, y: ch * 0.88))
            p.addLine(to: CGPoint(x: w * 0.94, y: ch * 0.14))
        }
        .stroke(
            palette.checkInk,
            style: StrokeStyle(lineWidth: max(1.7, geometry.checkStrokeWidth), lineCap: .round, lineJoin: .round)
        )
        .frame(width: geometry.checkGlyphWidth, height: geometry.checkGlyphWidth * 0.78)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func checkButtonView(diameter: CGFloat, rimFade: Double) -> some View {
        let shape = Circle()
        let ringDiameter = diameter - max(5.0, 5.5 * geometry.scaleFactor)
        let spec = WellnessPopupCategorySpec.forKind(item.kind)

        let buttonBody = Button(action: {
            if !holdToConfirm {
                onCheckTap()
            }
        }) {
            ZStack {
                if holdToConfirm {
                    Circle()
                        .stroke(palette.checkInk.opacity(0.16), lineWidth: max(1.5, 1.8 * geometry.scaleFactor))
                        .frame(width: ringDiameter, height: ringDiameter)
                    Circle()
                        .trim(from: 0, to: CGFloat(min(max(holdProgress, 0), 1)))
                        .stroke(
                            palette.holdProgressColor,
                            style: StrokeStyle(lineWidth: max(1.75, 2.1 * geometry.scaleFactor), lineCap: .round)
                        )
                        .frame(width: ringDiameter, height: ringDiameter)
                        .rotationEffect(.degrees(-90))
                }

                checkGlyphPathView()
                    .opacity(frameState.checkGlyphOpacity * (isConfirmPressed ? 0.60 : 1.0))
            }
            .frame(width: diameter, height: diameter, alignment: .center)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    onCheckPressChanged(true)
                }
                .onEnded { _ in
                    onCheckPressChanged(false)
                }
        )
        .accessibilityLabel(holdToConfirm ? "Hold to confirm \(spec.categoryLabel.lowercased())" : "Confirm \(spec.actionVerb.lowercased())")
        .accessibilityHint(holdToConfirm ? "Press and hold briefly, or press Return to confirm immediately" : spec.accessibilityHint)

        let opticalCircleBg = ZStack {
            if !reduceTransparency {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: diameter * 0.5, alpha: 1.0)
                    .clipShape(shape)
            }
            shape.fill(palette.checkBodyColor)
            if !reduceTransparency && holdProgress > 0.01 {
                shape.fill(palette.holdProgressColor.opacity(0.14 * holdProgress))
            }
            rimOverlay(in: shape)
        }
        .allowsHitTesting(false)

        let opticalCircleFallback = buttonBody
            .background(opticalCircleBg)
            .shadow(color: Color.black.opacity(palette.usesDarkGlassSurface ? 0.28 : 0.14), radius: 8 * geometry.scaleFactor, x: 0, y: 3 * geometry.scaleFactor)

        #if compiler(>=6.2)
        if #available(macOS 26.0, *), usesNativeGlass, !reduceTransparency {
            buttonBody
                .overlay(
                    rimOverlay(in: shape)
                        .opacity(rimFade)
                        .allowsHitTesting(false)
                )
                .glassEffect(.clear.tint(palette.checkLiquidGlassTint).interactive(), in: .circle)
                .glassEffectID("glass_pill_confirm_\(item.id.uuidString)", in: glassNamespace)
                .glassEffectTransition(.matchedGeometry)
                .shadow(color: Color.black.opacity(0.16), radius: 7 * geometry.scaleFactor, x: 0, y: 2.5 * geometry.scaleFactor)
        } else {
            opticalCircleFallback
        }
        #else
        opticalCircleFallback
        #endif
    }
}

// MARK: - Hold-to-Confirm & Interactive Stack Host Coordinator

struct GlassPillLeavingRow: Identifiable, Equatable {
    let id: UUID
    let item: WellnessReminderItem
    let slotY: CGFloat
    let startedAt: Date
    let hadCheck: Bool
}

final class LiquidGlassPillViewModel: ObservableObject {
    @Published var holdProgress: Double = 0.0
    @Published var isHoldingConfirm: Bool = false
    @Published var isConfirmPressed: Bool = false
    @Published var isConfirmHovered: Bool = false
    @Published var isHovered: Bool = false
    @Published var isExiting: Bool = false
    @Published var hoveredRowId: UUID? = nil
    @Published var pressedRowId: UUID? = nil
    @Published var leavingRows: [GlassPillLeavingRow] = []
    @Published var stackCollapseMinCount: Int = 1

    var trackedVisibleItems: [WellnessReminderItem] = []
    private var survivorSlideFromDeltaY: CGFloat = 0
    private var survivorSlideStartedAt: Date? = nil
    private var collapseResetWork: DispatchWorkItem?

    private var holdTimer: Timer?
    private var keyMonitor: Any?
    private let holdDuration: TimeInterval = 0.55

    deinit {
        cancelHoldTimer()
        removeKeyboardMonitor()
        collapseResetWork?.cancel()
    }

    func activeSlideOffsetY(at date: Date, reduceMotion: Bool) -> CGFloat {
        guard let startedAt = survivorSlideStartedAt else { return 0 }
        let elapsed = max(0, date.timeIntervalSince(startedAt))
        if elapsed >= GlassPillKinematics.stackCollapseSlideDuration {
            return 0
        }
        return GlassPillKinematics.stackSurvivorSlideOffsetY(
            fromDeltaY: survivorSlideFromDeltaY,
            elapsed: elapsed,
            reduceMotion: reduceMotion
        )
    }

    func syncVisibleItems(
        _ newVisible: [WellnessReminderItem],
        geometry: GlassPillGeometry,
        reduceMotion: Bool,
        clock: GlassPillClockController
    ) {
        let oldVisible = trackedVisibleItems
        trackedVisibleItems = newVisible
        guard !oldVisible.isEmpty, oldVisible != newVisible else { return }

        let oldCount = oldVisible.count
        let newCount = newVisible.count
        let newIds = Set(newVisible.map(\.id))

        let now = Date()
        for (oldIdx, oldItem) in oldVisible.enumerated() where !newIds.contains(oldItem.id) {
            let slotY = GlassPillKinematics.stackRowOffsetY(index: oldIdx, count: oldCount, geometry: geometry)
            let row = GlassPillLeavingRow(
                id: oldItem.id,
                item: oldItem,
                slotY: slotY,
                startedAt: now,
                hadCheck: (oldCount == 1)
            )
            leavingRows.append(row)
            let leavingId = row.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
                self?.leavingRows.removeAll { $0.id == leavingId }
            }
        }

        if oldCount > newCount, let survivor = newVisible.first,
           let oldIdx = oldVisible.firstIndex(where: { $0.id == survivor.id }) {
            let oldSlotY = GlassPillKinematics.stackRowOffsetY(index: oldIdx, count: oldCount, geometry: geometry)
            let newSlotY = GlassPillKinematics.stackRowOffsetY(index: 0, count: newCount, geometry: geometry)
            let delta = oldSlotY - newSlotY
            // If 2-row stack had slotPitch 1.55h (delta ~0.775h) or 3-row had >0, align clean 0.85h minimum visual sweep when 2->1
            let adjustedDelta: CGFloat
            if oldCount == 2 && newCount == 1 && abs(delta) > 1 {
                adjustedDelta = (delta >= 0 ? 1 : -1) * max(abs(delta), geometry.stackCollapseSlide)
            } else {
                adjustedDelta = delta
            }

            if !reduceMotion && abs(adjustedDelta) > 1 {
                stackCollapseMinCount = max(stackCollapseMinCount, oldCount)
                survivorSlideFromDeltaY = adjustedDelta
                survivorSlideStartedAt = now
                clock.beginStackTransitionWindow()
                collapseResetWork?.cancel()
                let reset = DispatchWorkItem { [weak self] in
                    self?.survivorSlideFromDeltaY = 0
                    self?.survivorSlideStartedAt = nil
                    self?.stackCollapseMinCount = 1
                }
                collapseResetWork = reset
                DispatchQueue.main.asyncAfter(deadline: .now() + GlassPillKinematics.stackCollapseSlideDuration + 0.05, execute: reset)
            }

            if newCount == 1 {
                clock.beginSplit()
            }
        }
    }

    func installHoverConfirmShortcut(onConfirm: @escaping () -> Void) {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isHovered, !self.isExiting else { return event }
            if let firstResponder = event.window?.firstResponder,
               firstResponder is NSTextView || firstResponder is NSTextField {
                return event
            }
            // Return (36), Keypad Enter (76), or Space (49) confirms immediately without needing to hold
            if event.keyCode == 36 || event.keyCode == 76 || event.keyCode == 49 {
                DispatchQueue.main.async {
                    onConfirm()
                }
                return nil
            }
            return event
        }
    }

    func removeKeyboardMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    func beginHold(reduceMotion: Bool, onComplete: @escaping () -> Void) {
        guard !isHoldingConfirm else { return }
        isHoldingConfirm = true
        holdProgress = 0.02
        holdTimer?.invalidate()
        HapticFeedbackService.shared.buttonTap()

        let tickInterval = 1.0 / 60.0
        holdTimer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            let next = min(1.0, self.holdProgress + (tickInterval / self.holdDuration))
            self.holdProgress = next
            if next >= 1.0 {
                timer.invalidate()
                self.holdTimer = nil
                self.isHoldingConfirm = false
                self.holdProgress = 0.0
                onComplete()
            }
        }
    }

    func cancelHold(reduceMotion: Bool) {
        holdTimer?.invalidate()
        holdTimer = nil
        isHoldingConfirm = false
        withAnimation(reduceMotion ? .easeOut(duration: 0.1) : .spring(response: 0.22, dampingFraction: 0.78)) {
            holdProgress = 0.0
        }
    }

    func cancelHoldTimer() {
        holdTimer?.invalidate()
        holdTimer = nil
    }
}

// MARK: - Live Glass Pill View (Single Clock, Zero CPU When Idle)

public struct LiquidGlassPillView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var envReduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Namespace private var glassMorphNamespace

    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @StateObject private var vm = LiquidGlassPillViewModel()
    @StateObject private var clock = GlassPillClockController()

    let items: [WellnessReminderItem]
    let batchTotal: Int
    let holdToConfirm: Bool
    let startsCollapsedAsOrb: Bool
    let metrics: WellnessPopupMetrics
    let onScreenDuration: TimeInterval
    let countdownProgress: Double
    let isPreview: Bool
    let isPositionPinned: Bool
    let entranceEdgeOffset: CGSize
    let riseTravelDistance: CGFloat
    let onHoverChanged: (Bool) -> Void
    let onConfirmBegin: () -> Void
    let onConfirmCurrent: (WellnessReminderItem) -> Void
    let onDismissAll: () -> Void

    public init(
        items: [WellnessReminderItem],
        batchTotal: Int = 1,
        holdToConfirm: Bool,
        startsCollapsedAsOrb: Bool = false,
        popupSize: WellnessPopupSize = .medium,
        popupScale: Double? = nil,
        onScreenDuration: TimeInterval = WellnessPopupMetrics.defaultDuration,
        countdownProgress: Double = 1.0,
        isPreview: Bool = false,
        isPositionPinned: Bool = false,
        entranceEdgeOffset: CGSize = CGSize(width: 0, height: -34),
        riseTravelDistance: CGFloat? = nil,
        onHoverChanged: @escaping (Bool) -> Void = { _ in },
        onConfirmBegin: @escaping () -> Void = {},
        onConfirmCurrent: @escaping (WellnessReminderItem) -> Void,
        onDismissAll: @escaping () -> Void = {}
    ) {
        self.items = items
        self.batchTotal = max(1, batchTotal)
        self.holdToConfirm = holdToConfirm
        self.startsCollapsedAsOrb = startsCollapsedAsOrb
        let resolvedMetrics = WellnessPopupMetrics(scale: popupScale ?? Double(popupSize.scaleFactor))
        self.metrics = resolvedMetrics
        self.onScreenDuration = max(WellnessPopupMetrics.minDuration, onScreenDuration)
        self.countdownProgress = countdownProgress
        self.isPreview = isPreview
        self.isPositionPinned = isPositionPinned
        self.entranceEdgeOffset = entranceEdgeOffset
        self.riseTravelDistance = riseTravelDistance ?? GlassPillGeometry(metrics: resolvedMetrics).riseTravel
        self.onHoverChanged = onHoverChanged
        self.onConfirmBegin = onConfirmBegin
        self.onConfirmCurrent = onConfirmCurrent
        self.onDismissAll = onDismissAll
    }

    private var reduceTransparency: Bool {
        envReduceTransparency || glassManager.systemReduceTransparency
    }

    private var increaseContrast: Bool {
        (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
    }

    private var frontItem: WellnessReminderItem {
        items.first ?? WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
    }

    private var geometry: GlassPillGeometry {
        GlassPillGeometry(metrics: metrics)
    }

    private var timingConfig: GlassPillTimingConfig {
        GlassPillTimingConfig.resolved(forOnScreenDuration: onScreenDuration)
    }

    public var body: some View {
        let geom = geometry
        let visibleItems = Array(items.prefix(GlassPillKinematics.maxVisibleStackCount))
        let displayItems = visibleItems.isEmpty ? [frontItem] : visibleItems
        let displayRowCount = max(displayItems.count, vm.stackCollapseMinCount)
        let rowSizes = displayItems.map { geom.pillSize(for: $0.title) }
        let maxComputedPillWidth = rowSizes.map(\.width).max() ?? geom.pillWidth(for: frontItem.title)
        let maxComputedPillHeight = rowSizes.map(\.height).max() ?? geom.h

        let reservedCheckWidth = geom.checkGap + geom.checkDiameter
        let totalRowWidth = maxComputedPillWidth + reservedCheckWidth + (22 * geom.scaleFactor)
        let activeTravel = (reduceMotion || isPositionPinned) ? 0 : riseTravelDistance
        let settledStackHeight = max(
            GlassPillKinematics.settledStackContentHeight(visibleCount: displayRowCount, geometry: geom),
            maxComputedPillHeight + 16
        )
        let isTimelineRunning = clock.isTimelineActive
        let timelineInterval: TimeInterval? = clock.isAmbientRimOnly ? (1.0 / 24.0) : nil

        return TimelineView(.animation(minimumInterval: timelineInterval, paused: !isTimelineRunning)) { timeline in
            let now = timeline.date
            let slideDeltaY = vm.activeSlideOffsetY(at: now, reduceMotion: reduceMotion)
            let prismaticAngle = clock.prismaticAngleDegrees(
                at: now,
                reduceMotion: reduceMotion,
                reduceTransparency: reduceTransparency
            )

            ZStack(alignment: .center) {
                // Departing stacked row blurs text & droplet-collapses in place over 0.25s while survivor slides
                ForEach(vm.leavingRows) { leaving in
                    let leaveElapsed = max(0, now.timeIntervalSince(leaving.startedAt))
                    let rawLeaveState = GlassPillKinematics.frameState(
                        phase: .confirmExiting(startedAt: leaving.startedAt),
                        elapsed: leaveElapsed,
                        config: timingConfig,
                        isHovered: false,
                        isPressed: leaving.hadCheck,
                        reduceMotion: reduceMotion
                    )
                    let adjustedLeaveState = leaving.hadCheck
                        ? rawLeaveState
                        : GlassPillFrameState(
                            phase: rawLeaveState.phase,
                            elapsed: rawLeaveState.elapsed,
                            widthFraction: rawLeaveState.widthFraction,
                            riseProgress: 1.0,
                            holdFloatOffsetY: 0,
                            pillOffsetX: 0,
                            pillOpacity: rawLeaveState.pillOpacity,
                            textRevealProgress: 1.0,
                            textBlurRadius: rawLeaveState.textBlurRadius,
                            textOpacity: rawLeaveState.textOpacity,
                            textScaleX: rawLeaveState.textScaleX,
                            iconOpacity: rawLeaveState.iconOpacity,
                            iconScale: rawLeaveState.iconScale,
                            checkEmergeProgress: 0,
                            checkGlyphOpacity: 0,
                            mergeBridgeProgress: 0,
                            dropletCollapseProgress: rawLeaveState.dropletCollapseProgress,
                            parkedFlightProgress: 0,
                            wakeProgress: 1.0,
                            ripples: []
                        )
                    let leaveSize = geom.pillSize(for: leaving.item.title)
                    let leavePalette = GlassPillPalette.resolve(
                        preset: settings.orbColorPreset,
                        colorTheme: settings.colorTheme,
                        kind: leaving.item.kind,
                        colorScheme: colorScheme,
                        reduceTransparency: reduceTransparency,
                        increaseContrast: increaseContrast
                    )

                    GlassPillSurfaceView(
                        item: leaving.item,
                        frameState: adjustedLeaveState,
                        geometry: geom,
                        palette: leavePalette,
                        fullPillWidth: leaveSize.width,
                        fullPillHeight: leaveSize.height,
                        riseTravelDistance: 0,
                        holdToConfirm: false,
                        holdProgress: 0,
                        isConfirmPressed: false,
                        isConfirmHovered: false,
                        reduceMotion: reduceMotion,
                        reduceTransparency: reduceTransparency,
                        increaseContrast: increaseContrast,
                        usesNativeGlass: false,
                        glassNamespace: glassMorphNamespace,
                        stepBadge: nil,
                        onPillTap: {},
                        onCheckTap: {},
                        onCheckPressChanged: { _ in }
                    )
                    .offset(y: leaving.slotY)
                    .allowsHitTesting(false)
                }

                // Active live pill(s): 1 pill uses full split/merge flow; 2-3 stack uses staggered 1.55h layout
                ForEach(Array(displayItems.enumerated()), id: \.element.id) { index, rowItem in
                    let isStacked = displayItems.count >= 2
                    let rowSize = geom.pillSize(for: rowItem.title)
                    let rowWidth = rowSize.width
                    let rowHeight = rowSize.height
                    let rowPalette = GlassPillPalette.resolve(
                        preset: settings.orbColorPreset,
                        colorTheme: settings.colorTheme,
                        kind: rowItem.kind,
                        colorScheme: colorScheme,
                        reduceTransparency: reduceTransparency,
                        increaseContrast: increaseContrast
                    )
                    let rowSlotY = GlassPillKinematics.stackRowOffsetY(index: index, count: displayItems.count, geometry: geom)
                    let isRowHovered = (vm.hoveredRowId == rowItem.id)
                    let isRowPressed = (isStacked ? (vm.pressedRowId == rowItem.id) : (vm.isConfirmPressed || vm.isHoldingConfirm))
                    let rowHoldProgress = isStacked ? ((vm.hoveredRowId == rowItem.id && vm.isHoldingConfirm) ? vm.holdProgress : 0.0) : vm.holdProgress

                    let rowState: GlassPillFrameState = {
                        if !isStacked {
                            return GlassPillKinematics.state(
                                phase: clock.phase,
                                at: now,
                                config: timingConfig,
                                isHovered: vm.isHovered,
                                isPressed: isRowPressed,
                                reduceMotion: reduceMotion
                            )
                        }

                        switch clock.phase {
                        case .entering(let startedAt):
                            let rawElapsed = max(0, now.timeIntervalSince(startedAt))
                            let staggered = GlassPillKinematics.stackRowStaggerElapsed(globalElapsed: rawElapsed, rowIndex: index)
                            return GlassPillKinematics.frameState(
                                phase: .entering(startedAt: startedAt),
                                elapsed: staggered,
                                config: timingConfig,
                                isHovered: isRowHovered,
                                isPressed: isRowPressed,
                                reduceMotion: reduceMotion
                            )
                        default:
                            let base = GlassPillKinematics.state(
                                phase: clock.phase,
                                at: now,
                                config: timingConfig,
                                isHovered: vm.isHovered,
                                isPressed: isRowPressed,
                                reduceMotion: reduceMotion
                            )
                            let showRowCheck = isRowHovered && (holdToConfirm || !reduceMotion)
                            return GlassPillFrameState(
                                phase: base.phase,
                                elapsed: base.elapsed,
                                widthFraction: 1.0,
                                riseProgress: 1.0,
                                holdFloatOffsetY: 0,
                                pillOffsetX: showRowCheck ? -0.585 : 0.0,
                                pillOpacity: base.pillOpacity,
                                textRevealProgress: 1.0,
                                textBlurRadius: 0,
                                textOpacity: 1.0,
                                textScaleX: 1.0,
                                iconOpacity: 1.0,
                                iconScale: 1.0,
                                checkEmergeProgress: showRowCheck ? 1.0 : 0.0,
                                checkGlyphOpacity: showRowCheck ? (isRowPressed ? 0.60 : 1.0) : 0.0,
                                mergeBridgeProgress: 0,
                                dropletCollapseProgress: 0,
                                parkedFlightProgress: 0,
                                wakeProgress: 1.0,
                                ripples: []
                            )
                        }
                    }()

                    GlassPillSurfaceView(
                        item: rowItem,
                        frameState: rowState,
                        geometry: geom,
                        palette: rowPalette,
                        fullPillWidth: rowWidth,
                        fullPillHeight: rowHeight,
                        riseTravelDistance: activeTravel,
                        holdToConfirm: holdToConfirm,
                        holdProgress: rowHoldProgress,
                        isConfirmPressed: isRowPressed,
                        isConfirmHovered: isRowHovered,
                        reduceMotion: reduceMotion,
                        reduceTransparency: reduceTransparency,
                        increaseContrast: increaseContrast,
                        usesNativeGlass: {
                            if #available(macOS 26.0, *) { return !reduceTransparency }
                            return false
                        }(),
                        glassNamespace: glassMorphNamespace,
                        stepBadge: nil,
                        prismaticAngleDegrees: prismaticAngle,
                        onPillTap: {
                            if !holdToConfirm {
                                triggerConfirm(item: rowItem, stackedCount: displayItems.count)
                            }
                        },
                        onCheckTap: {
                            if !holdToConfirm {
                                triggerConfirm(item: rowItem, stackedCount: displayItems.count)
                            }
                        },
                        onCheckPressChanged: { pressed in
                            if isStacked {
                                vm.pressedRowId = pressed ? rowItem.id : nil
                            } else {
                                vm.isConfirmPressed = pressed
                            }
                            if pressed {
                                if holdToConfirm && !vm.isHoldingConfirm {
                                    vm.beginHold(reduceMotion: reduceMotion) {
                                        triggerConfirm(item: rowItem, stackedCount: displayItems.count)
                                    }
                                }
                            } else if holdToConfirm {
                                vm.cancelHold(reduceMotion: reduceMotion)
                            }
                        }
                    )
                    .offset(y: rowSlotY + (index == 0 ? slideDeltaY : 0))
                    .onHover { inside in
                        withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.24, dampingFraction: 0.78)) {
                            vm.hoveredRowId = inside ? rowItem.id : (vm.hoveredRowId == rowItem.id ? nil : vm.hoveredRowId)
                        }
                    }
                }
            }
            .frame(width: totalRowWidth, height: settledStackHeight, alignment: .center)
            .frame(width: totalRowWidth, height: settledStackHeight + activeTravel, alignment: .top)
        }
        .onAppear {
            clock.isWindowHidden = false
            vm.isExiting = false
            vm.trackedVisibleItems = visibleItems
            clock.startEntrance(
                config: timingConfig,
                reduceMotion: reduceMotion,
                reduceTransparency: reduceTransparency,
                autoAdvanceToSplit: true,
                stackCount: visibleItems.count
            )
            vm.installHoverConfirmShortcut {
                triggerConfirm(item: frontItem, stackedCount: visibleItems.count)
            }
        }
        .onChange(of: items.map(\.id)) { _ in
            let nextVisible = Array(items.prefix(GlassPillKinematics.maxVisibleStackCount))
            vm.syncVisibleItems(nextVisible, geometry: geom, reduceMotion: reduceMotion, clock: clock)
        }
        .onDisappear {
            clock.isWindowHidden = true
            clock.stopAll()
            vm.cancelHoldTimer()
            vm.removeKeyboardMonitor()
        }
        .onHover { hovering in
            vm.isHovered = hovering
            clock.isPausedByHover = hovering
            onHoverChanged(hovering)
        }
        .background(
            Group {
                Button(action: { triggerConfirm(item: frontItem, stackedCount: visibleItems.count) }) { EmptyView() }
                    .keyboardShortcut(.defaultAction)
                Button(action: { triggerConfirm(item: frontItem, stackedCount: visibleItems.count) }) { EmptyView() }
                    .keyboardShortcut(.space, modifiers: [])
            }
            .labelsHidden()
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Confirm reminder")) {
            triggerConfirm(item: frontItem, stackedCount: visibleItems.count)
        }
        .accessibilityAction(named: Text("Dismiss reminder")) {
            onDismissAll()
        }
    }

    private func triggerConfirm(item: WellnessReminderItem, stackedCount: Int) {
        if stackedCount > 1 {
            vm.cancelHoldTimer()
            vm.pressedRowId = nil
            onConfirmBegin()
            onConfirmCurrent(item)
            return
        }
        guard !vm.isExiting else { return }
        vm.isExiting = true
        vm.cancelHoldTimer()
        onConfirmBegin()
        clock.beginConfirmExit {
            onConfirmCurrent(item)
        }
    }
}
