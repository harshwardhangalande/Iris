import AppKit
import SwiftUI
import Testing
@testable import Iris

@Suite("Wellness Floating Popup Polish, Contrast, Placement & Timer Tests")
struct WellnessPopupTests {

    private let allKinds = ["water", "blink", "posture", "stretch", "breath"]

    @Test("Glass Pill text ink meets WCAG AA (>= 4.5:1) in Light & Dark across all themes & presets")
    func pillInkContrastMeetsAA() {
        for preset in OrbColorPreset.allCases {
            for theme in IrisColorTheme.allCases {
                for scheme in [ColorScheme.dark, ColorScheme.light] {
                    for kind in allKinds {
                        let normal = GlassPillPalette.resolve(
                            preset: preset,
                            colorTheme: theme,
                            kind: kind,
                            colorScheme: scheme,
                            reduceTransparency: false,
                            increaseContrast: false
                        )
                        let opposing = (scheme == .light && preset == .irisTheme) ? 0.0 : 1.0
                        let worstSurface = RGBAColorSpec(
                            normal.pillBodySpec.r * normal.pillBodySpec.a + opposing * (1.0 - normal.pillBodySpec.a),
                            normal.pillBodySpec.g * normal.pillBodySpec.a + opposing * (1.0 - normal.pillBodySpec.a),
                            normal.pillBodySpec.b * normal.pillBodySpec.a + opposing * (1.0 - normal.pillBodySpec.a)
                        )
                        let ratio = normal.textInkSpec.contrastRatio(against: worstSurface)
                        #expect(ratio >= 4.5, "\(preset.rawValue) \(theme.rawValue) \(scheme) \(kind) contrast \(ratio) < 4.5")

                        let highContrast = GlassPillPalette.resolve(
                            preset: preset,
                            colorTheme: theme,
                            kind: kind,
                            colorScheme: scheme,
                            reduceTransparency: true,
                            increaseContrast: true
                        )
                        let highContrastRatio = highContrast.textInkSpec.contrastRatio(against: highContrast.pillBodySpec)
                        #expect(highContrastRatio >= 7.0, "High-contrast \(preset.rawValue) \(theme.rawValue) \(scheme) \(kind) \(highContrastRatio) < 7.0")
                    }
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

    @Test("Removed Glass Card style aliases normalize cleanly to Glass Pill")
    func removedCardAliasesResolveToPill() {
        #expect(ReminderAnimationStyle.fromStoredValue("auto") == .glassPill)
        #expect(ReminderAnimationStyle.fromStoredValue("glassCard") == .glassPill)
        #expect(ReminderAnimationStyle.fromStoredValue("pill") == .glassPill)
        #expect(ReminderAnimationStyle.allCases == [.glassPill, .glassOrb])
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
