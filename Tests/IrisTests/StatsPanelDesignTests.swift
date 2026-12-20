import SwiftUI
import Testing
@testable import Iris

@Suite("Stats panel layout and navigation")
struct StatsPanelDesignTests {
    private typealias Panel = IrisDesign.Now
    private typealias Layout = IrisDesign.Stats
    private typealias Space = IrisDesign.Space

    // Available interior below the toolbar in the fixed status panel.
    private var detailHeight: CGFloat {
        PanelLayout.size.height - 2 * Panel.verticalInset - Panel.header - Space.small
    }

    @Test("Daily and rank views occupy exactly the space below the toolbar")
    func rows() {
        let daily = Layout.hero + Layout.summary + Panel.button
        #expect(daily + 2 * Space.small == detailHeight)
        #expect(Layout.bloomHeight + Space.tight + Layout.bloomLabel == Layout.hero)
        #expect(Panel.panel.width - 2 * Space.regular - Layout.bloomWidth - Space.small >= 152)
        let ranks = CGFloat(IrisIdentityRank.allCases.count)
        let chart = ranks * Layout.rankRow + (ranks - 1) * Space.tight
        let controls = Layout.dateTarget + Space.large + Space.roomy
        #expect(controls + chart + 3 * Space.small == detailHeight)
        let width = PanelLayout.size.width - 2 * Space.regular
        let sides = 2 * (Layout.toolbarWidth + Space.tight + Layout.dayArrow)
        #expect(width - sides >= 64)
    }

    @Test("The calendar has room for all rows, including a Saturday start", arguments: [4, 5, 6])
    func calendar(weeks: Int) {
        let headings = Layout.dateTarget + Layout.monthMetrics + Layout.weekday + 2 * Space.small
        let height = (detailHeight - headings) / CGFloat(weeks) - Space.tight
        #expect(height >= 20)
        #expect(Layout.daysPerWeek == 7)
    }

    @Test("Day and month navigation end at today and reset without stale detail screens")
    func navigation() {
        let vm = PopoverViewModel()
        vm.resetNavigation(tab: "Stats")
        vm.stepDayForward()
        #expect(vm.selectedDateOffset == 0)
        #expect(!vm.canStepDayForward)
        vm.stepDayBackward()
        #expect(vm.shortDateTitle(for: vm.selectedDateOffset) == "Yesterday")
        #expect(vm.canStepDayForward)
        vm.showMonthCalendarView = true
        vm.stepCalendarMonth(-1)
        #expect(vm.canStepCalendarMonthForward)
        vm.stepCalendarMonth(1)
        #expect(!vm.canStepCalendarMonthForward)
        vm.resetNavigation(tab: "Stats")
        #expect(!vm.showMonthCalendarView)
        #expect(vm.selectedDateOffset == 0)
        vm.showScreenScoreExplainer = true
        vm.resetNavigation()
        #expect(vm.selectedTab == "Now")
        #expect(!vm.showScreenScoreExplainer)
        vm.showIdentityRankChart = true
        vm.resetNavigation(tab: "Stats")
        #expect(!vm.showIdentityRankChart)
    }
}

@Suite("Iris in Bloom")
struct BloomTests {
    private func stage(_ count: Int, day: String = "today") -> BloomStage {
        var stats = DailyStats(dateString: day)
        stats.wellnessCompleted = count
        return BloomStage(stats)
    }

    @Test("Growth follows real completed habits through full bloom", arguments: Array(1...8))
    func steps(count: Int) {
        var stats = DailyStats(dateString: "today")
        for _ in 0..<count { stats.applyWellnessCompleted() }
        let current = BloomStage(stats)
        #expect(current.count == count)
        #expect(current.start(after: stage(count - 1), today: true, reduceMotion: false) == count - 1)
        #expect(current.start(after: current, today: true, reduceMotion: false) == count)
        #expect(current.start(after: stage(0), today: true, reduceMotion: true) == count)
        #expect(current.start(after: stage(0), today: false, reduceMotion: false) == count)
    }

    @Test("Opening after missed events catches up only on the same day")
    func catchUp() {
        #expect(stage(6).start(after: stage(2), today: true, reduceMotion: false) == 2)
        #expect(stage(6).start(after: stage(2, day: "yesterday"), today: true, reduceMotion: false) == 6)
        #expect(stage(0).start(after: stage(7), today: true, reduceMotion: false) == 0)
    }

    @Test("Growth ignores screen score, additional habits and break events")
    func limits() {
        var stats = DailyStats(dateString: "today")
        stats.applyBreakSkipped()
        stats.applyBreakCompleted()
        #expect(BloomStage(stats).count == 0)
        for _ in 0..<11 { stats.applyWellnessCompleted() }
        #expect(BloomStage(stats).count == 8)
        #expect(stats.wellnessCompleted == 11)
        #expect(stage(-1).count == 0)
    }

    @Test("All flower layers decode from the SwiftPM resource bundle")
    func resources() {
        for layer in BloomPart.allCases {
            #expect(layer.image != nil, "Missing \(layer.rawValue)")
        }
    }
}

@Suite("Moonlit choreography")
struct MoonlitTests {
    @Test("Every milestone settles before the next habit", arguments: Array(1...8))
    func endpoints(step: Int) {
        let start = MoonlitTime(progress: Double(step - 1))
        let end = MoonlitTime(progress: Double(step))
        #expect(start.phase(step) == 0)
        #expect(end.phase(step) == 1)
        #expect(end.sway == 0)
        #expect(end.swing(step) == 0)
        #expect(end.phase(step + 1) == 0)
    }

    @Test("The outer petals open in order and the last star settles at eight")
    func highlights() {
        let wings = MoonlitTime(progress: 3.15)
        #expect(wings.phase(4, delay: 0.03, span: 0.72) > 0)
        #expect(wings.phase(4, delay: 0.17, span: 0.72) == 0)
        #expect(MoonlitTime(progress: 7).phase(8) == 0)
        #expect(MoonlitTime(progress: 8).phase(8, delay: 0.45, span: 0.53) == 1)
    }
}
