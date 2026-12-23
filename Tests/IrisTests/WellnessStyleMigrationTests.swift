import Foundation
import Testing
@testable import Iris

@Suite("Reminder Style Trim & Legacy Migration Tests", .serialized)
struct WellnessStyleMigrationTests {
    @Test("Fresh installs default to Glass Orb with hold-to-confirm disabled")
    func freshInstallDefaults() {
        let result = ReminderStyleMigration.migrate(
            rawValue: nil,
            hasStoredKey: false,
            alreadyMigrated: false,
            currentHoldToConfirm: false
        )
        #expect(result.style == .glassOrb)
        #expect(!result.holdToConfirmEnabled)
        #expect(result.shouldPersistMigration)
    }

    @Test("All legacy reminder styles migrate deterministically to the orb")
    func legacyMigrationMatrix() {
        let autoRes = ReminderStyleMigration.migrate(rawValue: "auto", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(autoRes.style == .glassOrb)
        #expect(!autoRes.holdToConfirmEnabled)

        let playfulRes = ReminderStyleMigration.migrate(rawValue: "playful", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(playfulRes.style == .glassOrb)

        let pillRes = ReminderStyleMigration.migrate(rawValue: "pill", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(pillRes.style == .glassOrb)

        let legacyCardRes = ReminderStyleMigration.migrate(rawValue: "glassCard", hasStoredKey: true, alreadyMigrated: true, currentHoldToConfirm: false)
        #expect(legacyCardRes.style == .glassOrb)
        #expect(legacyCardRes.shouldPersistMigration)

        let legacyMascotCard = ReminderStyleMigration.migrate(rawValue: "mascotCard", hasStoredKey: true, alreadyMigrated: true, currentHoldToConfirm: false)
        #expect(legacyMascotCard.style == .glassOrb)
        #expect(legacyMascotCard.shouldPersistMigration)

        let orbRes = ReminderStyleMigration.migrate(rawValue: "orb", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(orbRes.style == .glassOrb)

        let heldRes = ReminderStyleMigration.migrate(rawValue: "held", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(heldRes.style == .glassOrb)
        #expect(heldRes.holdToConfirmEnabled)

        let stackRes = ReminderStyleMigration.migrate(rawValue: "combined", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(stackRes.style == .glassOrb)
        #expect(!stackRes.holdToConfirmEnabled)
    }

    @Test("Unknown and post-migration values handle safely without overriding user hold toggle")
    func unknownAndPostMigrationSafety() {
        let unknownRes = ReminderStyleMigration.migrate(rawValue: "unexpectedStyle_v99", hasStoredKey: true, alreadyMigrated: false, currentHoldToConfirm: false)
        #expect(unknownRes.style == .glassOrb)
        #expect(!unknownRes.holdToConfirmEnabled)

        let postMig = ReminderStyleMigration.migrate(rawValue: "glassPill", hasStoredKey: true, alreadyMigrated: true, currentHoldToConfirm: false)
        #expect(postMig.style == .glassOrb)
        #expect(!postMig.holdToConfirmEnabled)
        #expect(postMig.shouldPersistMigration)

        let emptyRes = ReminderStyleMigration.migrate(rawValue: "   ", hasStoredKey: true, alreadyMigrated: true, currentHoldToConfirm: true)
        #expect(emptyRes.style == .glassOrb)
        #expect(emptyRes.holdToConfirmEnabled)
        #expect(emptyRes.shouldPersistMigration)
    }

    @Test("ReminderAnimationStyle exposes only the orb")
    func canonicalStyles() {
        #expect(ReminderAnimationStyle.allCases == [.glassOrb])
        #expect(ReminderAnimationStyle.fromStoredValue("auto") == .glassOrb)
        #expect(ReminderAnimationStyle.fromStoredValue("mascotCard") == .glassOrb)
        #expect(ReminderAnimationStyle.fromStoredValue("glassCard") == .glassOrb)
        #expect(ReminderAnimationStyle.fromStoredValue("held") == .glassOrb)
        #expect(ReminderAnimationStyle.fromStoredValue("orb") == .glassOrb)
        #expect(ReminderAnimationStyle.fromStoredValue("unknown") == nil)
    }

    @Test("Nearest-edge entrance vector rises from closest visibleFrame edge")
    func nearestEdgeEntranceVectors() {
        let visible = NSRect(x: 0, y: 0, width: 1440, height: 870)
        let nearTop = NSRect(x: 520, y: 740, width: 388, height: 112)
        #expect(WellnessManager.edgeEntranceVector(for: nearTop, in: visible) == CGSize(width: 0, height: -34))

        let nearBottom = NSRect(x: 520, y: 18, width: 388, height: 112)
        #expect(WellnessManager.edgeEntranceVector(for: nearBottom, in: visible) == CGSize(width: 0, height: 34))

        let nearRight = NSRect(x: 1030, y: 380, width: 388, height: 112)
        #expect(WellnessManager.edgeEntranceVector(for: nearRight, in: visible) == CGSize(width: 42, height: 0))

        let nearLeft = NSRect(x: 18, y: 380, width: 388, height: 112)
        #expect(WellnessManager.edgeEntranceVector(for: nearLeft, in: visible) == CGSize(width: -42, height: 0))
    }

    @Test("Orb stacks co-due reminders automatically while deduplicating identical non-front kinds")
    func automaticStackingLogic() {
        var active = [WellnessReminderItem(title: "Hydration", icon: "drop.fill", kind: "water")]
        var batch = 1
        var pending: [WellnessReminderItem] = []

        let stacked1 = WellnessManager.enqueueReminder(
            WellnessReminderItem(title: "Blink", icon: "eye.fill", kind: "blink"),
            into: &active,
            batchTotal: &batch,
            pendingQueue: &pending,
            stackAutomatically: true
        )
        #expect(stacked1)
        #expect(active.count == 2)
        #expect(batch == 2)
        #expect(pending.isEmpty)

        // Updating non-front kind replaces duplicate cleanly without bloating stack
        _ = WellnessManager.enqueueReminder(
            WellnessReminderItem(title: "Blink updated", icon: "eye.fill", kind: "blink"),
            into: &active,
            batchTotal: &batch,
            pendingQueue: &pending,
            stackAutomatically: true
        )
        #expect(active.count == 2)
        #expect(active.last?.title == "Blink updated")

        // Non-stacking presentation queues sequentially instead of stacking
        var queuedActive = [WellnessReminderItem(title: "Hydration", icon: "drop.fill", kind: "water")]
        var queuedBatch = 1
        var queuedPending: [WellnessReminderItem] = []
        let stackedQueue = WellnessManager.enqueueReminder(
            WellnessReminderItem(title: "Blink", icon: "eye.fill", kind: "blink"),
            into: &queuedActive,
            batchTotal: &queuedBatch,
            pendingQueue: &queuedPending,
            stackAutomatically: false
        )
        #expect(!stackedQueue)
        #expect(queuedActive.count == 1)
        #expect(queuedPending.count == 1)
    }

    @Test("Smoky dark Glass Pill maintains >= 4.5:1 foreground contrast over pure white and clear separation over black")
    func smokyPillWorstCaseContrast() {
        let tint = RGBAColorSpec(0.14, 0.155, 0.195, 0.82)
        let overWhite = RGBAColorSpec(
            tint.r * tint.a + 1.0 * (1.0 - tint.a),
            tint.g * tint.a + 1.0 * (1.0 - tint.a),
            tint.b * tint.a + 1.0 * (1.0 - tint.a)
        )
        let pureWhite = RGBAColorSpec(1, 1, 1)
        #expect(pureWhite.contrastRatio(against: overWhite) >= 4.5)

        let overBlack = RGBAColorSpec(tint.r * tint.a, tint.g * tint.a, tint.b * tint.a)
        let pureBlack = RGBAColorSpec(0, 0, 0)
        #expect(overBlack.contrastRatio(against: pureBlack) >= 1.25)
    }

    @Test("Popup size presets scale monotonically across Pill & Orb while preserving 28pt hit targets and 18pt screen margins")
    func popupSizeScalingAndMargins() {
        #expect(WellnessPopupSize.allCases == [.small, .medium, .large])
        #expect(WellnessPopupSize.small.pillHeight < WellnessPopupSize.medium.pillHeight)
        #expect(WellnessPopupSize.medium.pillHeight < WellnessPopupSize.large.pillHeight)
        #expect(WellnessPopupSize.small.pillMaxWidth < WellnessPopupSize.medium.pillMaxWidth)
        #expect(WellnessPopupSize.medium.pillMaxWidth < WellnessPopupSize.large.pillMaxWidth)
        #expect(WellnessPopupSize.small.orbDiameter < WellnessPopupSize.medium.orbDiameter)
        #expect(WellnessPopupSize.medium.orbDiameter < WellnessPopupSize.large.orbDiameter)

        // Continuous slider scale 0.75x ... 2.00x (reaching 68pt orb and 104pt pill) + clamping
        #expect(WellnessPopupMetrics.minDuration == 1.0)
        #expect(WellnessPopupMetrics.maxDuration == 30.0)
        #expect(WellnessPopupMetrics.defaultDuration == 6.0)
        let compact = WellnessPopupMetrics(scale: 0.75)
        let standard = WellnessPopupMetrics(scale: 1.00)
        let xl = WellnessPopupMetrics(scale: 2.00)
        let clampedLow = WellnessPopupMetrics(scale: -5.0)
        let clampedHigh = WellnessPopupMetrics(scale: 99.0)

        #expect(clampedLow == compact)
        #expect(clampedHigh == xl)
        #expect(compact.orbDiameter == 26)
        #expect(standard.orbDiameter == 34)
        #expect(xl.orbDiameter == 68)
        #expect(xl.pillMaxWidth > 800)

        let secondaryDisplay = NSRect(x: -1920, y: 0, width: 1920, height: 1055)
        for scale in [0.75, 1.00, 1.45, 2.00] {
            let m = WellnessPopupMetrics(scale: scale)
            #expect(m.confirmButtonDiameter >= 28)
            for style in ReminderAnimationStyle.allCases {
                let width = WellnessReminderFloatingView.panelWidth(for: style, metrics: m)
                let frame = WellnessManager.computeWindowFrame(
                    visibleFrame: secondaryDisplay,
                    windowSize: NSSize(width: width, height: 102),
                    horizontalPosition: 1.0,
                    verticalPosition: 0.0
                )
                let visiblePopupRight = frame.maxX - WellnessReminderFloatingView.horizontalInset
                let visiblePopupTop = frame.maxY - WellnessReminderFloatingView.verticalInset
                #expect(secondaryDisplay.maxX - visiblePopupRight >= 17.5)
                #expect(secondaryDisplay.maxY - visiblePopupTop >= 17.5)
                #expect(frame.minX >= secondaryDisplay.minX)
            }
        }
    }
}

@Suite("Orb presentation")
struct OrbPresentationTests {
    @Test("Previously selected styles restore as orbs and keep confirmation preferences")
    func restoreOrb() {
        for oldStyle in ["glassPill", "glassCard", "detailCard", "glassOrb"] {
            let name = "Iris.Tests.Orb." + UUID().uuidString
            let defaults = UserDefaults(suiteName: name)!
            defer { defaults.removePersistentDomain(forName: name) }
            let settings = AppSettings(defaults: defaults)
            settings.holdToConfirmEnabled = true
            settings.reminderAnimation = oldStyle
            let restored = AppSettings(defaults: defaults)
            #expect(restored.reminderStyle == .glassOrb)
            #expect(restored.holdToConfirmEnabled)
            #expect(defaults.string(forKey: "iris_reminderAnimation") == "glassOrb")
        }
    }

    @Test("Orb migration is idempotent")
    func idempotentMigration() {
        let next = ReminderStyleMigration.migrate(rawValue: "glassOrb", hasStoredKey: true,
                                                  alreadyMigrated: true, currentHoldToConfirm: false)
        #expect(!next.shouldPersistMigration)
        #expect(!next.holdToConfirmEnabled)
    }

    @Test("Expanded orb confirmations fit the scaled row grid")
    func stackedConfirmations() {
        for scale in [0.75, 1.0, 1.25, 1.5, 2.0] {
            let row = GlassPillGeometry(metrics: WellnessPopupMetrics(scale: scale))
            #expect(row.stackPitch == 80 * CGFloat(scale))
            for count in 1...3 {
                let size = GlassPillKinematics.settledStackContentHeight(visibleCount: count, geometry: row)
                for index in 0..<count {
                    let y = GlassPillKinematics.stackRowOffsetY(index: index, count: count, geometry: row)
                    #expect(abs(y) + row.h / 2 <= size / 2)
                }
            }
        }
    }
}
