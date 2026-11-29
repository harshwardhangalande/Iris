import Foundation
import Testing
@testable import Iris

@Suite("Companion On/Off Switch Across App Tests", .serialized)
struct CompanionToggleTests {
    private static let mascotNames = MascotCharacter.allCases.map(\.name)

    @Test("ContextualCopyEngine omits mascot names across wellness, breaks, and courtesy resume when companionEnabled is false")
    func copyOmitsCompanionWhenDisabled() {
        let settings = AppSettings.shared
        let prevCompanion = settings.companionEnabled
        let prevCopy = settings.contextualCopyEnabled
        defer {
            settings.companionEnabled = prevCompanion
            settings.contextualCopyEnabled = prevCopy
        }

        settings.contextualCopyEnabled = true
        settings.companionEnabled = false

        let kinds = ["water", "blink", "posture", "stretch", "breath"]
        let sampleDates: [Date] = [2, 8, 14, 19, 23].compactMap { hour in
            Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: hour, minute: 15))
        }

        for mascot in MascotCharacter.allCases {
            for kind in kinds {
                for date in sampleDates {
                    for _ in 0..<8 {
                        let headline = ContextualCopyEngine.shared.wellnessHeadline(
                            kind: kind,
                            character: mascot,
                            date: date,
                            continuousWorkMinutes: 45
                        )
                        for name in Self.mascotNames {
                            #expect(
                                !headline.localizedCaseInsensitiveContains(name),
                                "Headline '\(headline)' leaked companion name '\(name)' while companionEnabled is false"
                            )
                        }
                    }
                }
            }

            for breakType in [BreakType.shortBreak, .longBreak] {
                for date in sampleDates {
                    for _ in 0..<10 {
                        let guidance = ContextualCopyEngine.shared.breakGuidance(
                            for: breakType,
                            character: mascot,
                            continuousWorkMinutes: 50,
                            streakDays: 5,
                            date: date
                        )
                        for name in Self.mascotNames {
                            #expect(
                                !guidance.localizedCaseInsensitiveContains(name),
                                "Guidance '\(guidance)' leaked companion name '\(name)' while companionEnabled is false"
                            )
                        }
                    }
                }
            }

            let courtesy = ContextualCopyEngine.shared.courtesyResumeSubtitle(character: mascot)
            #expect(courtesy == "Paused quietly until your call ended")
            for name in Self.mascotNames {
                #expect(!courtesy.localizedCaseInsensitiveContains(name))
            }
        }

        settings.companionEnabled = true
        let enabledCourtesy = ContextualCopyEngine.shared.courtesyResumeSubtitle(character: .ollie)
        #expect(!enabledCourtesy.isEmpty && enabledCourtesy != "Paused quietly until your call ended")
    }

    @Test("Companion toggle persists in UserDefaults and disables pet interactions cleanly")
    func togglePersistenceAndPetGuard() {
        let settings = AppSettings.shared
        let prevCompanion = settings.companionEnabled
        defer {
            settings.companionEnabled = prevCompanion
        }

        settings.companionEnabled = false
        #expect(UserDefaults.standard.object(forKey: "iris_companionEnabled") as? Bool == false)

        let popoverVM = PopoverViewModel.shared
        popoverVM.petReactionText = "Temp quip"
        popoverVM.isPetCelebrating = true
        popoverVM.triggerPetReaction(character: .ollie, eyeScore: 90, streakDays: 3)
        #expect(popoverVM.petReactionText == nil)
        #expect(!popoverVM.isPetCelebrating)

        let settingsVM = SettingsViewModel.shared
        settingsVM.benchPetReaction = "Temp bench quip"
        settingsVM.isBenchPetCelebrating = true
        settingsVM.triggerBenchPet(character: .pip, eyeScore: 90, streakDays: 3)
        #expect(settingsVM.benchPetReaction == nil)
        #expect(!settingsVM.isBenchPetCelebrating)

        settings.companionEnabled = true
        #expect(UserDefaults.standard.object(forKey: "iris_companionEnabled") as? Bool == true)
    }
}
