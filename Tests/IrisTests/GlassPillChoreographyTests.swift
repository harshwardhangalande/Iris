import AppKit
import SwiftUI
import Testing
@testable import Iris

@Suite("Iris Glass Pill Choreography, Metaball, Parked Orb & Stack Tests")
struct GlassPillChoreographyTests {

    @Test("Measured h-relative geometry matches Iris capsule, check button, orb & stack specs")
    func measuredGeometryRatiosMatchSpec() {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let h = geom.h

        #expect(h == 42)
        #expect(abs((geom.sidePadding / h) - 0.43) < 0.02)
        #expect(abs((geom.iconWidth / h) - 0.21) < 0.015)
        #expect(abs((geom.iconToTextGap / h) - 0.15) < 0.015)
        #expect(geom.checkDiameter == h)
        #expect(abs((geom.checkGap / h) - 0.17) < 0.015)
        #expect(abs((geom.checkGlyphWidth / h) - 0.29) < 0.015)
        #expect(abs((geom.pillSplitShiftLeft / h) - 0.585) < 0.01)
        #expect(abs((geom.riseTravel / h) - 1.50) < 0.01)
        #expect(abs((geom.parkedOrbDiameter / h) - 0.35) < 0.03)
        #expect(abs((geom.parkedOrbIconWidth / h) - 0.14) < 0.02)
        #expect(abs((geom.stackPitch / h) - 1.55) < 0.02)
        #expect(abs((geom.stackCollapseSlide / h) - 0.85) < 0.03)

        let waterW = geom.pillWidth(for: "Drink some water")
        let longerW = geom.pillWidth(for: "Drop your shoulders and relax jaw softly")
        #expect(waterW >= h * 3.40 - 1.0 && waterW <= h * 3.95)
        #expect(longerW > waterW)
    }

    @Test("Entrance (0-0.2s) unfolds width 60%->100%, blur-reveals L->R, and fades icon in behind text")
    func entranceUnfoldRevealAndRipples() {
        let start = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.00, config: .referenceStoryboard)
        let mid = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.10, config: .referenceStoryboard)
        let done = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.22, config: .referenceStoryboard)

        #expect(abs(start.widthFraction - 0.60) < 0.001)
        #expect(start.textRevealProgress == 0)
        #expect(start.iconOpacity == 0)

        #expect(mid.widthFraction > 0.75 && mid.widthFraction < 1.0)
        #expect(mid.textRevealProgress > 0.25 && mid.textRevealProgress < 1.0)
        #expect(mid.iconOpacity > 0.0 && mid.iconOpacity < 0.85)
        #expect(!mid.ripples.isEmpty)

        #expect(abs(done.widthFraction - 1.0) < 0.001)
        #expect(abs(done.textRevealProgress - 1.0) < 0.001)
        #expect(done.textBlurRadius == 0)
        #expect(abs(done.iconOpacity - 1.0) < 0.001)
    }

    @Test("Rise curve exposes 1.2s default constant and matches reference 0.4s=50%, 1.2s=90%, 2.1s=settled milestones")
    func riseMilestonesAndSingleConstant() {
        #expect(GlassPillKinematics.defaultRiseDuration == 1.2)
        #expect(GlassPillKinematics.referenceRiseDuration == 2.1)

        let half = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.40, config: .referenceStoryboard)
        let ninety = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 1.20, config: .referenceStoryboard)
        let settled = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 2.10, config: .referenceStoryboard)

        #expect(half.riseProgress >= 0.44 && half.riseProgress <= 0.64)
        #expect(ninety.riseProgress >= 0.86 && ninety.riseProgress <= 0.96)
        #expect(abs(settled.riseProgress - 1.0) < 0.001)
    }

    @Test("Check split delays ~0.15s, separates by 0.585h over 0.55s, and delays glyph fade until ~0.4s in")
    func checkSplitAndDelayedGlyphReveal() {
        let beforeSplit = GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.10)
        let midSplitNoGlyph = GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.35)
        let lateSplitGlyphIn = GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.62)
        let splitDone = GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.72)

        #expect(beforeSplit.checkEmergeProgress == 0)
        #expect(beforeSplit.pillOffsetX == 0)

        #expect(midSplitNoGlyph.checkEmergeProgress > 0.35 && midSplitNoGlyph.checkEmergeProgress < 0.90)
        #expect(midSplitNoGlyph.checkGlyphOpacity == 0)

        #expect(lateSplitGlyphIn.checkGlyphOpacity > 0.25)
        #expect(abs(splitDone.checkEmergeProgress - 1.0) < 0.001)
        #expect(abs(splitDone.pillOffsetX - (-0.585)) < 0.001)
        #expect(abs(splitDone.checkGlyphOpacity - 1.0) < 0.001)
    }

    @Test("Hold float gently rises ~6.5pt/2s, freezes on hover, and press dims glyph to 60%")
    func holdFloatAndPressFeedback() {
        let unhovered2s = GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 2.0, isHovered: false, isPressed: false)
        let hovered2s = GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 2.0, isHovered: true, isPressed: false)
        let pressed = GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 0.2, isHovered: true, isPressed: true)

        #expect(unhovered2s.holdFloatOffsetY <= -6.0 && unhovered2s.holdFloatOffsetY >= -7.0)
        #expect(hovered2s.holdFloatOffsetY == 0)
        #expect(abs(pressed.checkGlyphOpacity - 0.60) < 0.001)
    }

    @Test("Confirm exit bridges liquid metaball ~0.10s, blurs text out, and vanishes droplet at 0.25s")
    func confirmExitMetaballAndDropletCollapse() {
        let bridgePeak = GlassPillKinematics.frameState(phase: .confirmExiting(startedAt: .distantPast), elapsed: 0.09)
        let blurring = GlassPillKinematics.frameState(phase: .confirmExiting(startedAt: .distantPast), elapsed: 0.17)
        let done = GlassPillKinematics.frameState(phase: .confirmExiting(startedAt: .distantPast), elapsed: 0.25)

        #expect(bridgePeak.mergeBridgeProgress > 0.85)
        #expect(blurring.textBlurRadius > 4.0)
        #expect(blurring.dropletCollapseProgress > 0.30)
        #expect(abs(done.dropletCollapseProgress - 1.0) < 0.001)
        #expect(done.pillOpacity == 0)

        let metaball = PillMetaballShape(pillWidth: 140, pillHeight: 42, pillCenterOffsetX: -12, circleCenterOffsetX: 70, circleRadius: 21, waistPinch: 0.7)
        let path = metaball.path(in: CGRect(x: 0, y: 0, width: 260, height: 60))
        #expect(!path.isEmpty)
    }

    @Test("Unattended exit morphs pill into 0.35h orb with centered 0.14h icon and flies along upward Bezier arc")
    func parkedExitAndOrbDockRules() {
        let midFlight = GlassPillKinematics.frameState(phase: .parkedExiting(startedAt: .distantPast), elapsed: 0.35)
        let landed = GlassPillKinematics.frameState(phase: .parkedExiting(startedAt: .distantPast), elapsed: 0.60)

        #expect(midFlight.parkedFlightProgress > 0.20 && midFlight.parkedFlightProgress < 0.95)
        #expect(midFlight.iconCenterBlend > 0.85)
        #expect(abs(landed.parkedFlightProgress - 1.0) < 0.001)
        #expect(abs(landed.heightScale - 0.35) < 0.02)
        #expect(abs(landed.iconScale - 0.667) < 0.02)

        let startPt = CGPoint(x: 720, y: 120)
        let endPt = CGPoint(x: 720, y: 840)
        let arcMid = GlassPillKinematics.parkedFlightPoint(from: startPt, to: endPt, progress: 0.5)
        #expect(arcMid.y > startPt.y && arcMid.y < endPt.y)

        // Parked queue deduplicates same kind & evicts oldest past 3
        var dock: [ParkedOrbEntry] = []
        let t0 = Date()
        ParkedOrbWindowController.enqueueParkedEntry(item: WellnessReminderItem(title: "Water", icon: "drop.fill", kind: "water"), isPreview: false, now: t0, into: &dock)
        ParkedOrbWindowController.enqueueParkedEntry(item: WellnessReminderItem(title: "Blink", icon: "eye.fill", kind: "blink"), isPreview: false, now: t0.addingTimeInterval(1), into: &dock)
        ParkedOrbWindowController.enqueueParkedEntry(item: WellnessReminderItem(title: "Posture", icon: "figure.walk", kind: "posture"), isPreview: false, now: t0.addingTimeInterval(2), into: &dock)
        ParkedOrbWindowController.enqueueParkedEntry(item: WellnessReminderItem(title: "Water 2", icon: "drop.fill", kind: "water"), isPreview: false, now: t0.addingTimeInterval(3), into: &dock)
        #expect(dock.count == 3)
        #expect(dock.last?.item.title == "Water 2")
        ParkedOrbWindowController.enqueueParkedEntry(item: WellnessReminderItem(title: "Breath", icon: "wind", kind: "breath"), isPreview: false, now: t0.addingTimeInterval(4), into: &dock)
        #expect(dock.count == 3)
        #expect(!dock.contains(where: { $0.item.kind == "blink" }))

        let notchVisible = NSRect(x: 0, y: 74, width: 1512, height: 868)
        let dockRect = ParkedOrbWindowController.dockFrame(forScreenVisible: notchVisible, orbCount: 3, geometry: GlassPillGeometry(metrics: WellnessPopupMetrics(scale: 1.0)))
        #expect(dockRect.maxY <= notchVisible.maxY)
    }

    @Test("Stack spaces pills 1.55h center-to-center, staggers entrance, and slides survivor 0.85h over 0.70s ease-out")
    func stackSpacingStaggerAndSlideCollapse() {
        let geom = GlassPillGeometry(metrics: WellnessPopupMetrics(scale: 1.0))
        let y0 = GlassPillKinematics.stackRowOffsetY(index: 0, count: 2, geometry: geom)
        let y1 = GlassPillKinematics.stackRowOffsetY(index: 1, count: 2, geometry: geom)
        #expect(abs((y1 - y0) - geom.stackPitch) < 0.01)

        #expect(GlassPillKinematics.stackRowStaggerElapsed(globalElapsed: 0.25, rowIndex: 0) == 0.25)
        #expect(abs(GlassPillKinematics.stackRowStaggerElapsed(globalElapsed: 0.25, rowIndex: 1) - 0.10) < 0.001)

        let slideStart = GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.0)
        let slideMid = GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.35)
        let slideDone = GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.70)
        #expect(abs(slideStart - geom.stackCollapseSlide) < 0.01)
        #expect(slideMid > 0 && slideMid < slideStart * 0.3)
        #expect(slideDone == 0)
        #expect(GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.2, reduceMotion: true) == 0)
    }

    @Test("Palettes meet WCAG >= 4.5:1 contrast across Light/Dark & Reduce Transparency, and Reduce Motion disables motion")
    func palettesAccessibilityAndIdleClock() {
        for preset in OrbColorPreset.allCases {
            for scheme in [ColorScheme.dark, ColorScheme.light] {
                for rt in [false, true] {
                    let pal = GlassPillPalette.resolve(
                        preset: preset,
                        colorTheme: .biophilicSage,
                        kind: "water",
                        colorScheme: scheme,
                        reduceTransparency: rt,
                        increaseContrast: true
                    )
                    let bg = pal.pillBodySpec
                    let fg = pal.textInkSpec
                    #expect(fg.contrastRatio(against: bg) >= 4.5, "Contrast low for \(preset.rawValue) \(scheme) rt=\(rt)")
                }
            }
        }

        let rmState = GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.5, reduceMotion: true)
        #expect(rmState.riseProgress == 1.0)
        #expect(rmState.widthFraction == 1.0)
        #expect(rmState.ripples.isEmpty)
        #expect(rmState.holdFloatOffsetY == 0)

        let clock = GlassPillClockController()
        #expect(!clock.isTimelineActive)
        clock.startEntrance(config: .standard, reduceMotion: false)
        #expect(clock.isTimelineActive)
        clock.isWindowHidden = true
        #expect(!clock.isTimelineActive)
        clock.stopAll()
        #expect(!clock.isTimelineActive)
    }
}
