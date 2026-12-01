import AppKit
import SwiftUI
import Testing
@testable import Iris

@Suite("Wellness Floating Popup Round 2 Layout, Button Contrast & Margin Tests")
struct WellnessPopupRound2Tests {
    @Test("Glass Pill foreground text contrast meets WCAG AA (>= 4.5:1) across presets & themes")
    func glassPillInkContrast() {
        let kinds = ["water", "blink", "posture", "stretch", "breath", "custom"]
        for preset in OrbColorPreset.allCases {
            for scheme in [ColorScheme.dark, ColorScheme.light] {
                for increaseContrast in [false, true] {
                    for kind in kinds {
                        let palette = GlassPillPalette.resolve(
                            preset: preset,
                            colorTheme: .biophilicSage,
                            kind: kind,
                            colorScheme: scheme,
                            reduceTransparency: false,
                            increaseContrast: increaseContrast
                        )
                        let opposing = (scheme == .light && preset == .irisTheme) ? 0.0 : 1.0
                        let surface = RGBAColorSpec(
                            palette.pillBodySpec.r * palette.pillBodySpec.a + opposing * (1.0 - palette.pillBodySpec.a),
                            palette.pillBodySpec.g * palette.pillBodySpec.a + opposing * (1.0 - palette.pillBodySpec.a),
                            palette.pillBodySpec.b * palette.pillBodySpec.a + opposing * (1.0 - palette.pillBodySpec.a)
                        )
                        let ratio = palette.textInkSpec.contrastRatio(against: surface)
                        #expect(
                            ratio >= 4.5,
                            "Glass Pill text contrast too low for \(preset.rawValue) \(kind) (\(scheme), ic=\(increaseContrast)): \(ratio)"
                        )
                    }
                }
            }
        }
    }

    @Test("Short action verbs match Round 2 concise specs")
    func shortActionVerbs() {
        #expect(WellnessPopupCategorySpec.forKind("water").actionVerb == "Sip")
        #expect(WellnessPopupCategorySpec.forKind("blink").actionVerb == "Blink")
        #expect(WellnessPopupCategorySpec.forKind("posture").actionVerb == "Sit Up")
        #expect(WellnessPopupCategorySpec.forKind("stretch").actionVerb == "Stretch")
        #expect(WellnessPopupCategorySpec.forKind("breath").actionVerb == "Exhale")
    }

    @Test("Orphan balancer joins short trailing words without altering compact phrases")
    func orphanWordBalancer() {
        let longPhrase = "Look across the room and blink three times"
        let balanced = WellnessPopupTextLayout.balanceTrailingOrphan(longPhrase)
        #expect(balanced == "Look across the room and blink three\u{00A0}times")

        let twoWords = "Blink slowly"
        #expect(WellnessPopupTextLayout.balanceTrailingOrphan(twoWords) == twoWords)

        let longLastWord = "Roll your wrists and stretch shoulders"
        #expect(WellnessPopupTextLayout.balanceTrailingOrphan(longLastWord) == longLastWord)
    }

    @Test("Floating popup panel dimensions and screen-edge margins enforce 18pt clearance inside visibleFrame")
    func visualMarginAndDimensions() {
        #expect(WellnessPopupSize.medium.pillHeight == 52)
        #expect(WellnessReminderFloatingView.panelWidth >= 480)
        #expect(WellnessManager.visualCardEdgeMargin >= 16 && WellnessManager.visualCardEdgeMargin <= 20)

        let panelSize = NSSize(width: WellnessReminderFloatingView.panelWidth, height: 102)
        let notchVisible = NSRect(x: 0, y: 74, width: 1512, height: 868)
        let topRightPanel = WellnessManager.computeWindowFrame(
            visibleFrame: notchVisible,
            windowSize: panelSize,
            horizontalPosition: 1.0,
            verticalPosition: 0.0
        )

        let visualRightEdge = topRightPanel.maxX - WellnessReminderFloatingView.horizontalInset
        let visualTopEdge = topRightPanel.maxY - WellnessReminderFloatingView.verticalInset
        let rightMargin = notchVisible.maxX - visualRightEdge
        let topMargin = notchVisible.maxY - visualTopEdge

        #expect(abs(rightMargin - 18.0) <= 1.0, "Expected ~18pt trailing margin, got \(rightMargin)")
        #expect(abs(topMargin - 18.0) <= 1.0, "Expected ~18pt top margin below menu bar, got \(topMargin)")

        let externalLeftVisible = NSRect(x: -1920, y: 0, width: 1920, height: 1055)
        let bottomLeftPanel = WellnessManager.computeWindowFrame(
            visibleFrame: externalLeftVisible,
            windowSize: panelSize,
            horizontalPosition: 0.0,
            verticalPosition: 1.0
        )
        let visualLeftEdge = bottomLeftPanel.minX + WellnessReminderFloatingView.horizontalInset
        let visualBottomEdge = bottomLeftPanel.minY + WellnessReminderFloatingView.verticalInset
        let leftMargin = visualLeftEdge - externalLeftVisible.minX
        let bottomMargin = visualBottomEdge - externalLeftVisible.minY

        #expect(abs(leftMargin - 18.0) <= 1.0, "Expected ~18pt leading margin, got \(leftMargin)")
        #expect(abs(bottomMargin - 18.0) <= 1.0, "Expected ~18pt bottom margin, got \(bottomMargin)")

        #expect(abs(WellnessManager.normalizedHorizontalSlider(0.05) - 0.0) < 0.0001)
        #expect(abs(WellnessManager.normalizedHorizontalSlider(0.50) - 0.5) < 0.0001)
        #expect(abs(WellnessManager.normalizedHorizontalSlider(0.95) - 1.0) < 0.0001)
        #expect(abs(WellnessManager.normalizedVerticalSlider(0.02) - 0.0) < 0.0001)
        #expect(abs(WellnessManager.normalizedVerticalSlider(0.90) - 1.0) < 0.0001)
    }

    @Test("Dark Glass Pill body remains distinguishable from pure black backdrops")
    func darkSurfaceSeparatesFromPureBlack() {
        let pureBlack = RGBAColorSpec(0, 0, 0)
        let darkBody = GlassPillPalette.resolve(
            preset: .irisTheme,
            colorTheme: .biophilicSage,
            kind: "water",
            colorScheme: .dark,
            reduceTransparency: false,
            increaseContrast: false
        ).pillBodySpec
        let darkOverBlack = RGBAColorSpec(darkBody.r * darkBody.a, darkBody.g * darkBody.a, darkBody.b * darkBody.a)
        #expect(darkOverBlack.relativeLuminance > 0.005)
        #expect(darkOverBlack.contrastRatio(against: pureBlack) >= 1.10)
    }
}
