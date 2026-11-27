import AppKit
import SwiftUI
import Testing
@testable import Iris

@Suite("Wellness Floating Popup Polish, Contrast, Placement & Timer Tests")
struct WellnessPopupTests {

    private let allKinds = ["water", "blink", "posture", "stretch", "breath"]

    @Test("All 5 reminder category and action inks meet WCAG AA (>= 4.5:1) in Light & Dark across all themes")
    func accentLabelContrastMeetsAA() {
        for theme in IrisColorTheme.allCases {
            for scheme in [ColorScheme.dark, ColorScheme.light] {
                let playfulSurface = WellnessPopupPalette.surfaceReferenceRGB(colorScheme: scheme, variant: .playful)
                let classicSurface = WellnessPopupPalette.surfaceReferenceRGB(colorScheme: scheme, variant: .classic)

                for kind in allKinds {
                    let ink = WellnessPopupPalette.accessibleInkSpec(
                        kind: kind,
                        colorTheme: theme,
                        colorScheme: scheme,
                        increaseContrast: false
                    )
                    let playfulContrast = ink.contrastRatio(against: playfulSurface)
                    let classicContrast = ink.contrastRatio(against: classicSurface)
                    #expect(playfulContrast >= 5.0, "Playful \(theme.rawValue) \(scheme) \(kind) contrast \(playfulContrast) < 5.0")
                    #expect(classicContrast >= 5.0, "Classic \(theme.rawValue) \(scheme) \(kind) contrast \(classicContrast) < 5.0")

                    let worstPlayful = WellnessPopupPalette.worstCaseCompositeSurfaceRGB(colorScheme: scheme, variant: .playful)
                    let worstClassic = WellnessPopupPalette.worstCaseCompositeSurfaceRGB(colorScheme: scheme, variant: .classic)
                    #expect(ink.contrastRatio(against: worstPlayful) >= 4.5, "Worst-case frosted Playful \(theme.rawValue) \(scheme) \(kind) < 4.5")
                    #expect(ink.contrastRatio(against: worstClassic) >= 4.5, "Worst-case frosted Classic \(theme.rawValue) \(scheme) \(kind) < 4.5")

                    let highContrastInk = WellnessPopupPalette.accessibleInkSpec(
                        kind: kind,
                        colorTheme: theme,
                        colorScheme: scheme,
                        increaseContrast: true
                    )
                    #expect(highContrastInk.contrastRatio(against: playfulSurface) >= 7.0)
                    #expect(highContrastInk.contrastRatio(against: classicSurface) >= 7.0)
                }
            }
        }
    }

    @Test("Context action symbols replace bolt icon and provide distinct per-reminder verbs")
    func categorySpecsAndContextSymbols() {
        var seenCategories = Set<String>()
        var seenVerbs = Set<String>()
        for kind in allKinds {
            let spec = WellnessPopupCategorySpec.forKind(kind)
            #expect(!spec.categoryLabel.isEmpty)
            #expect(!spec.actionVerb.isEmpty)
            #expect(!spec.actionSymbol.isEmpty)
            #expect(spec.actionSymbol != "bolt.fill")
            #expect(NSImage(systemSymbolName: spec.actionSymbol, accessibilityDescription: nil) != nil)
            seenCategories.insert(spec.categoryLabel)
            seenVerbs.insert(spec.actionVerb)
        }
        #expect(seenCategories.count == 5)
        #expect(seenVerbs.count == 5)
    }

    @Test("Visual variant resolution follows uiStyle when Adaptive and honors explicit overrides")
    func visualVariantResolution() {
        #expect(WellnessPopupVisualVariant.resolve(reminderAnimation: "auto", uiStyle: .playful) == .playful)
        #expect(WellnessPopupVisualVariant.resolve(reminderAnimation: "auto", uiStyle: .classic) == .classic)
        #expect(WellnessPopupVisualVariant.resolve(reminderAnimation: "playful", uiStyle: .classic) == .playful)
        #expect(WellnessPopupVisualVariant.resolve(reminderAnimation: "pill", uiStyle: .playful) == .classic)
    }

    @Test("Notch and multi-display computeWindowFrame stays strictly inside visibleFrame")
    func multiDisplayAndNotchSafePlacement() {
        // Simulated 16-inch MacBook Pro display with ~38pt notch menu bar & ~74pt Dock
        let builtInVisible = NSRect(x: 0, y: 74, width: 1728, height: 1005)
        let cardSize = NSSize(width: WellnessReminderFloatingView.panelWidth, height: 156)

        // Highest top setting (0.02) must never overlap menu bar / notch (visibleFrame.maxY = 1079)
        let topRight = WellnessManager.computeWindowFrame(
            visibleFrame: builtInVisible,
            windowSize: cardSize,
            horizontalPosition: 0.95,
            verticalPosition: 0.02
        )
        #expect(topRight.maxY <= builtInVisible.maxY)
        #expect(topRight.maxX <= builtInVisible.maxX)
        #expect(topRight.minY >= builtInVisible.minY)

        // Lowest bottom setting (0.90) must stay clear above the Dock
        let bottomCenter = WellnessManager.computeWindowFrame(
            visibleFrame: builtInVisible,
            windowSize: cardSize,
            horizontalPosition: 0.50,
            verticalPosition: 0.90
        )
        #expect(bottomCenter.minY >= builtInVisible.minY)
        #expect(bottomCenter.maxY <= builtInVisible.maxY)

        // External left-arranged display with negative origin X
        let leftExternalVisible = NSRect(x: -1920, y: 0, width: 1920, height: 1055)
        let externalTopLeft = WellnessManager.computeWindowFrame(
            visibleFrame: leftExternalVisible,
            windowSize: cardSize,
            horizontalPosition: 0.05,
            verticalPosition: 0.02
        )
        #expect(externalTopLeft.minX >= leftExternalVisible.minX)
        #expect(externalTopLeft.maxX <= leftExternalVisible.maxX)
        #expect(externalTopLeft.maxY <= leftExternalVisible.maxY)
    }

    @Test("Countdown controller pauses smoothly on hover, resumes cleanly, and triggers expiry once")
    func countdownHoverPauseAndResume() {
        let controller = WellnessCountdownController()
        var expiredCount = 0

        controller.start(duration: 10.0, initialPause: false) {
            expiredCount += 1
        }
        #expect(controller.remainingFraction == 1.0)
        #expect(controller.isPaused == false)

        // 4 seconds pass unpaused -> 0.6 remaining
        controller.advance(by: 4.0)
        #expect(abs(controller.remainingFraction - 0.6) < 0.001)
        #expect(expiredCount == 0)

        // Hover pauses timer -> advancing does not consume remaining time
        controller.setPaused(true)
        #expect(controller.isPaused == true)
        controller.advance(by: 8.0)
        #expect(abs(controller.remainingFraction - 0.6) < 0.001)
        #expect(expiredCount == 0)

        // Unhover resumes -> remaining 6 seconds completes cleanly once
        controller.setPaused(false)
        controller.advance(by: 6.0)
        #expect(controller.remainingFraction == 0.0)
        #expect(expiredCount == 1)

        // Extra ticks never re-fire expiry
        controller.advance(by: 5.0)
        #expect(expiredCount == 1)
    }
}
