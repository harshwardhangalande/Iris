import Foundation
import Testing
@testable import Iris

@Suite("Settings Search Tests")
struct SettingsSearchTests {

    @Test("Every sidebar section is represented with unique items and valid metadata")
    func catalogIntegrity() {
        let items = SettingsSearchIndex.allItems
        #expect(!items.isEmpty)

        let ids = items.map(\.id)
        #expect(Set(ids).count == ids.count)

        let idSet = Set(ids)
        for section in SettingsSidebarSection.allCases {
            #expect(
                items.contains(where: { $0.target.section == section }),
                "Expected at least one searchable option for \(section.rawValue)"
            )
        }

        for item in items {
            #expect(!item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if item.target.statsSubTab != nil {
                #expect(item.target.section == .stats)
            }
            if item.target.section == .stats {
                #expect(item.target.statsSubTab != nil)
            }
            if item.target.customizeBreakScreen != nil {
                #expect(item.target.section == .screenBreaks)
            }
            if item.target.section == .screenBreaks {
                #expect(item.target.customizeBreakScreen != nil)
            }
            if let fallback = item.target.fallbackAnchorID {
                #expect(idSet.contains(fallback))
            }
        }
    }

    @Test("Empty or whitespace query returns all items grouped in sidebar order")
    func emptyQueryGrouping() {
        let emptyGroups = SettingsSearchIndex.searchGroups(query: "")
        let whitespaceGroups = SettingsSearchIndex.searchGroups(query: "   \n\t ")

        #expect(emptyGroups == whitespaceGroups)
        #expect(emptyGroups.map(\.section) == SettingsSidebarSection.allCases)
        #expect(SettingsSearchIndex.flattenedItems(from: emptyGroups).count == SettingsSearchIndex.allItems.count)
    }

    @Test("Multi-word, case-insensitive, diacritic-insensitive, and synonym matching")
    func queryMatchingAndSynonyms() {
        let queriesAndExpectedIDs: [(String, String)] = [
            ("  break dur ", "screenBreaks.shortBreakDuration"),
            ("20-20-20", "screenBreaks.shortBreakInterval"),
            ("hardcore", "screenBreaks.enforcement"),
            ("obs", "smartPause.screenShare"),
            ("haptics", "sounds.trackpadHaptics"),
            ("crunch weekend", "general.crunchPause"),
            ("drink water", "wellness.water"),
            ("screensaver", "lockScreen.overScreenSaver"),
            ("càdence", "screenBreaks.shortBreakInterval"),
            ("welcome tour", "about.replayTour"),
            ("aurora", "customize.ambientBackground")
        ]

        for (query, expectedID) in queriesAndExpectedIDs {
            let flat = SettingsSearchIndex.flattenedItems(from: SettingsSearchIndex.searchGroups(query: query))
            #expect(
                flat.contains(where: { $0.id == expectedID }),
                "Query '\(query)' should include \(expectedID)"
            )
        }

        let noMatches = SettingsSearchIndex.searchGroups(query: "zzzz_nonexistent_option_999")
        #expect(noMatches.isEmpty)
    }

    @Test("Exact and title matches outrank keyword-only matches within a section")
    func relevanceRanking() {
        let durationGroups = SettingsSearchIndex.searchGroups(query: "Break duration")
        let screenBreaksGroup = durationGroups.first(where: { $0.section == .screenBreaks })
        #expect(screenBreaksGroup?.items.first?.id == "screenBreaks.shortBreakDuration")

        let volumeGroups = SettingsSearchIndex.searchGroups(query: "Volume")
        let soundsGroup = volumeGroups.first(where: { $0.section == .sounds })
        #expect(soundsGroup?.items.first?.id == "sounds.volume")
    }

    @Test("Conditional targets resolve to mounted fallback containers when hidden")
    func conditionalAnchorResolution() {
        let hiddenState = SettingsSearchAvailability(
            soundEnabled: false,
            screenEdgeGlowEnabled: false,
            breakStyle: "splitScreen"
        )
        let expandedState = SettingsSearchAvailability(
            soundEnabled: true,
            screenEdgeGlowEnabled: true,
            breakStyle: "liquidGlass"
        )

        let ambientItem = SettingsSearchIndex.allItems.first(where: { $0.id == "customize.ambientBackground" })!
        #expect(ambientItem.target.resolvedAnchorID(using: hiddenState) == "customize.backgroundStyle")
        #expect(ambientItem.target.resolvedAnchorID(using: expandedState) == "customize.ambientBackground")

        let textureItem = SettingsSearchIndex.allItems.first(where: { $0.id == "customize.texture" })!
        #expect(textureItem.target.resolvedAnchorID(using: hiddenState) == "customize.texture")
        #expect(textureItem.target.resolvedAnchorID(using: expandedState) == "customize.backgroundStyle")

        let soundThemeItem = SettingsSearchIndex.allItems.first(where: { $0.id == "sounds.soundTheme" })!
        #expect(soundThemeItem.target.resolvedAnchorID(using: hiddenState) == "sounds.enableChimes")
        #expect(soundThemeItem.target.resolvedAnchorID(using: expandedState) == "sounds.soundTheme")

        let glowLeadItem = SettingsSearchIndex.allItems.first(where: { $0.id == "screenBreaks.edgeGlowLeadTime" })!
        #expect(glowLeadItem.target.resolvedAnchorID(using: hiddenState) == "screenBreaks.edgeGlowEnabled")
        #expect(glowLeadItem.target.resolvedAnchorID(using: expandedState) == "screenBreaks.edgeGlowLeadTime")
    }

    @MainActor
    @Test("SettingsViewModel navigation switches sections, sub-tabs, and clears transient state on close")
    func viewModelNavigationTransitions() {
        let expandedAvailability = SettingsSearchAvailability(
            soundEnabled: true,
            screenEdgeGlowEnabled: true,
            breakStyle: "liquidGlass"
        )
        let vm = SettingsViewModel()
        vm.selectedSection = .general
        vm.searchText = "aurora"

        let ambientItem = SettingsSearchIndex.allItems.first(where: { $0.id == "customize.ambientBackground" })!
        vm.navigate(to: ambientItem, availability: expandedAvailability)

        #expect(vm.selectedSection == .screenBreaks)
        #expect(vm.showCustomizeBreakScreen == true)
        #expect(vm.highlightedAnchorID == "customize.ambientBackground")
        #expect(vm.pendingScrollRequest?.anchorID == "customize.ambientBackground")
        #expect(vm.pendingScrollRequest?.section == .screenBreaks)

        let breakDurationItem = SettingsSearchIndex.allItems.first(where: { $0.id == "screenBreaks.shortBreakDuration" })!
        vm.navigate(to: breakDurationItem, availability: expandedAvailability)

        #expect(vm.selectedSection == .screenBreaks)
        #expect(vm.showCustomizeBreakScreen == false)
        #expect(vm.highlightedAnchorID == "screenBreaks.shortBreakDuration")

        let monthlyItem = SettingsSearchIndex.allItems.first(where: { $0.id == "stats.monthlyReport" })!
        vm.navigate(to: monthlyItem, availability: expandedAvailability)

        #expect(vm.selectedSection == .stats)
        #expect(vm.selectedStatsSubTab == .monthly)
        #expect(vm.highlightedAnchorID == "stats.monthlyReport")

        vm.resetTransientSearchStateOnClose()
        #expect(vm.searchText.isEmpty)
        #expect(vm.highlightedAnchorID == nil)
        #expect(vm.pendingScrollRequest == nil)
    }

    @MainActor
    @Test("SettingsViewModel keyboard selection cycles and wraps cleanly through matching results")
    func keyboardSelectionCycling() {
        let vm = SettingsViewModel()
        vm.searchText = "break"
        vm.syncSearchSelection(for: vm.searchText)

        let flat = SettingsSearchIndex.flattenedItems(
            from: SettingsSearchIndex.searchGroups(query: vm.searchText)
        )
        #expect(flat.count >= 2)
        #expect(vm.selectedSearchItemID == flat.first?.id)

        vm.moveSearchSelection(step: 1)
        #expect(vm.selectedSearchItemID == flat[1].id)

        vm.moveSearchSelection(step: -1)
        #expect(vm.selectedSearchItemID == flat[0].id)

        vm.moveSearchSelection(step: -1)
        #expect(vm.selectedSearchItemID == flat.last?.id)

        vm.clearSearch()
        #expect(vm.selectedSearchItemID == nil)
    }

    @MainActor
    @Test("Empty or whitespace queries ignore keyboard submit/arrow moves and preserve active tab")
    func emptySubmitAndMoveAreNoOps() {
        let vm = SettingsViewModel()
        vm.selectedSection = .lockScreen
        vm.searchText = ""

        vm.moveSearchSelection(step: 1)
        vm.activateSelectedOrTopSearchResult(
            settings: AppSettings.shared
        )
        #expect(vm.selectedSection == .lockScreen)
        #expect(vm.selectedSearchItemID == nil)
        #expect(vm.highlightedAnchorID == nil)

        vm.searchText = "   \t\n "
        vm.moveSearchSelection(step: -1)
        vm.activateSelectedOrTopSearchResult(
            settings: AppSettings.shared
        )
        #expect(vm.selectedSection == .lockScreen)
        #expect(vm.selectedSearchItemID == nil)
        #expect(vm.highlightedAnchorID == nil)
    }

    @MainActor
    @Test("Planned break add anchor falls back to Scheduled Breaks while editing and Cmd+F requests focus")
    func plannedBreakAndSearchFocus() {
        let availability = SettingsSearchAvailability(
            soundEnabled: true,
            screenEdgeGlowEnabled: true,
            breakStyle: "splitScreen"
        )
        let vm = SettingsViewModel()
        vm.isAddingPlannedBreak = true

        let addBreakItem = SettingsSearchIndex.allItems.first(where: { $0.id == "plannedBreaks.addBreak" })!
        vm.navigate(to: addBreakItem, availability: availability)
        #expect(vm.selectedSection == .plannedBreaks)
        #expect(vm.highlightedAnchorID == "plannedBreaks.scheduled")
        #expect(vm.pendingScrollRequest?.anchorID == "plannedBreaks.scheduled")

        let previousFocus = vm.focusSearchRequestToken
        vm.requestSearchFocus()
        #expect(vm.focusSearchRequestToken != previousFocus)
    }
}
