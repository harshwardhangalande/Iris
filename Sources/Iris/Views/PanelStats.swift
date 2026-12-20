import SwiftUI

struct PanelStats: View {
    private typealias Layout = IrisDesign.Stats
    private typealias Panel = IrisDesign.Now
    private typealias Space = IrisDesign.Space
    private typealias TypeStyle = IrisDesign.Typography

    @ObservedObject var vm: PopoverViewModel
    @ObservedObject var settings: AppSettings
    @ObservedObject var stats: StatsManager
    let timer: TimerManager
    let appearance: IrisDesign.Appearance

    let bloomMemory: BloomMemory

    private var dailyVisible: Bool {
        !vm.showIdentityRankChart && !vm.showMonthCalendarView && !vm.showScreenScoreExplainer
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: IrisDesign.Radius.popover, style: .continuous)
        VStack(spacing: Space.small) {
            header.frame(height: Panel.header)
            if vm.showIdentityRankChart {
                IdentityRankChartView(lifetimeActions: stats.lifetimeRestActionsCount, appearance: appearance) {
                    vm.showIdentityRankChart = false
                }
            } else if vm.showMonthCalendarView {
                calendar(stats.monthlyReport(for: vm.selectedCalendarMonthDate))
            } else if vm.showScreenScoreExplainer {
                scoreGuide(stats.stats(for: vm.selectedDateOffset))
            } else {
                daily(stats.stats(for: vm.selectedDateOffset))
            }
        }
        .padding(.horizontal, Space.regular)
        .padding(.vertical, Panel.verticalInset)
        .frame(width: Panel.panel.width, height: Panel.panel.height)
        .font(TypeStyle.body)
        .symbolRenderingMode(.monochrome)
        .foregroundStyle(appearance.primary)
        .background(IrisDesign.clear.modifier(IrisDesign.Glass(shape: shape, role: .popover, appearance: appearance)))
    }

    private var header: some View {
        HStack(spacing: Space.tight) {
            Button {
                vm.resetNavigation()
            } label: {
                HStack(spacing: Space.tight) {
                    Image(systemName: "chevron.left").font(IrisDesign.Icon.inline)
                    Text("Timer").font(TypeStyle.action)
                }
                .frame(height: Panel.header).contentShape(Rectangle())
            }
            .buttonStyle(PanelNavigationStyle(appearance: appearance))
            .accessibilityLabel("Back to timer")
            .frame(width: dailyVisible ? Layout.toolbarWidth : nil, alignment: .leading)
            if dailyVisible {
                stepper(vm.shortDateTitle(for: vm.selectedDateOffset))
            } else {
                Spacer(minLength: Space.zero)
            }
            PanelToolbar(vm: vm, timer: timer, settings: settings, appearance: appearance,
                         calendar: vm.selectedTab != "Now" && !vm.showMonthCalendarView ? openCalendar : nil)
        }
    }

    private func openCalendar() {
        vm.selectedCalendarMonthDate = Calendar.current.date(byAdding: .day, value: vm.selectedDateOffset, to: Date()) ?? Date()
        vm.showScreenScoreExplainer = false
        vm.showMonthCalendarView = true
    }

    private func stepper(_ title: String, monthly: Bool = false) -> some View {
        let canAdvance = monthly ? vm.canStepCalendarMonthForward : vm.canStepDayForward
        let width = monthly ? Layout.dateTarget : Layout.dayArrow
        return HStack(spacing: Space.zero) {
            icon("chevron.left", monthly ? "Previous month" : "Previous day", width: width) {
                if monthly { vm.stepCalendarMonth(-1) } else { vm.stepDayBackward() }
            }
            Text(title).font(TypeStyle.action).lineLimit(1).minimumScaleFactor(Layout.minimumScale)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            icon("chevron.right", monthly ? "Next month" : "Next day", width: width) {
                if monthly { vm.stepCalendarMonth(1) } else { vm.stepDayForward() }
            }
            .foregroundStyle(canAdvance ? appearance.primary : appearance.unavailable)
            .disabled(!canAdvance)
        }
    }

    private func icon(_ symbol: String, _ title: String, width: CGFloat = Layout.dateTarget,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(IrisDesign.Icon.inline)
                .frame(width: width, height: Layout.dateTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(PanelNavigationStyle(appearance: appearance))
        .accessibilityLabel(title)
        .help(title)
    }

    private func daily(_ day: DailyStats) -> some View {
        VStack(spacing: Space.small) {
            let bloom = BloomStage(day)
            HStack(spacing: Space.small) {
                Button {
                    vm.showScreenScoreExplainer = true
                } label: {
                    score(day)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(scoreSummary(day))
                .accessibilityHint("Shows how your screen score is calculated.")
                .help("How your screen score works")

                Button {
                    HapticFeedbackService.shared.buttonTap()
                    vm.showScreenScoreExplainer = true
                } label: {
                    VStack(spacing: Space.tight) {
                        IrisBloomView(stage: bloom, today: vm.selectedDateOffset == 0,
                                      appearance: appearance, bloomMemory: bloomMemory)
                            .id(bloom.day)
                            .id(appearance.reduceMotion)
                            .frame(width: Layout.bloomWidth, height: Layout.bloomHeight)
                        HStack(spacing: Space.tight) {
                            if settings.statsFlankStyle == .legend {
                                Image(systemName: "leaf.fill").foregroundStyle(appearance.habitMarker)
                            }
                            Text("\(bloom.count) of \(BloomStage.goal)").font(TypeStyle.action).monospacedDigit()
                            Text("habits").foregroundStyle(appearance.secondary)
                        }
                        .frame(height: Layout.bloomLabel)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Iris in Bloom, \(bloom.count) of \(BloomStage.goal) habits completed")
                .accessibilityHint("Shows how habits and breaks affect your screen score.")
                .help("How Iris in Bloom works")
            }
            .frame(height: Layout.hero)
            HStack(spacing: Space.zero) {
                metric("Screen time", day.formattedWorkTime)
                divider
                metric("Break goal", "\(day.breaksCompleted) / \(settings.dailyBreakGoal)")
                divider
                if vm.selectedDateOffset == 0 {
                    metric("Streak", "\(stats.currentStreakDays) " + (stats.currentStreakDays == 1 ? "day" : "days"))
                } else {
                    metric("Skipped", "\(day.breaksSkipped + day.advanceSkips)")
                }
            }
            .frame(height: Layout.summary)
            .background(appearance.control, in: RoundedRectangle(cornerRadius: IrisDesign.Radius.medium, style: .continuous))
            Button {
                SettingsViewModel.shared.selectedStatsSubTab = vm.selectedDateOffset == 0 ? .today : .monthly
                SettingsViewModel.shared.selectedReportMonthDate = Calendar.current.date(byAdding: .day, value: vm.selectedDateOffset, to: Date()) ?? Date()
                MenuBarManager.shared.openSettingsTab(section: .stats)
            } label: {
                HStack(spacing: Space.small) {
                    Text("Detailed reports")
                    Image(systemName: "arrow.up.right").font(IrisDesign.Icon.inline).accessibilityHidden(true)
                }
                .font(TypeStyle.action)
                .frame(maxWidth: .infinity)
                .frame(height: Panel.button)
                .contentShape(IrisDesign.Radius.capsule)
            }
            .buttonStyle(PanelActionStyle(appearance: appearance, primary: false))
        }
    }

    private var divider: some View {
        Rectangle().fill(appearance.separator)
            .frame(width: appearance.lineWidth, height: Layout.metricDivider)
            .accessibilityHidden(true)
    }

    private func compliance(_ day: DailyStats) -> String {
        day.totalBreaksScheduled == 0 ? "—" : "\(Int((day.breakComplianceRatio * 100).rounded()))%"
    }

    private func score(_ day: DailyStats) -> some View {
        let style = settings.statsFlankStyle
        return VStack(alignment: .leading, spacing: Space.tight) {
            HStack(spacing: Space.tight) {
                if style == .legend {
                    Image(systemName: "chart.bar.fill").foregroundStyle(appearance.scoreMarker)
                }
                Text("Screen score")
                Image(systemName: "info.circle")
            }
            .font(TypeStyle.action)
            .foregroundStyle(appearance.secondary)
            HStack(alignment: .firstTextBaseline, spacing: Space.zero) {
                Text(day.hasEnoughScreenTime ? "\(day.eyeScore)" : "—")
                    .font(!day.hasEnoughScreenTime && style == .sparkline ? TypeStyle.title : TypeStyle.display)
                if day.hasEnoughScreenTime {
                    Text("%").font(TypeStyle.title).foregroundStyle(appearance.secondary)
                }
            }
            if !day.hasEnoughScreenTime {
                Text("After 15 min of work or a break event")
                    .font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if style == .sparkline {
                trend(week)
            } else if style != .minimal && day.hasEnoughScreenTime {
                HStack(spacing: Space.tight) {
                    Image(systemName: "cup.and.saucer").font(IrisDesign.Icon.inline)
                        .foregroundStyle(style == .legend ? appearance.breakMarker : appearance.accent)
                    Text("Breaks taken").foregroundStyle(appearance.secondary)
                    Text(compliance(day)).monospacedDigit().font(TypeStyle.action)
                }
                .lineLimit(1).minimumScaleFactor(Layout.minimumScale)
                if style == .legend {
                    Label("\(day.overtimeIntervalsCount) late", systemImage: "bolt.fill")
                        .font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                }
            }
        }
    }

    private var week: [DailyStats] {
        (-6...0).map { stats.stats(for: vm.selectedDateOffset + $0) }
    }

    private func trend(_ days: [DailyStats]) -> some View {
        let best = days.filter(\.hasEnoughScreenTime).map(\.eyeScore).max()
        return HStack(spacing: Space.small) {
            HStack(alignment: .bottom, spacing: Space.tight) {
                ForEach(days.indices, id: \.self) { index in
                    let height = CGFloat(days[index].eyeScore) / 100 * Layout.plotHeight
                    IrisDesign.Radius.capsule.fill(appearance.accent)
                        .frame(width: Layout.bar, height: max(Space.tight, height))
                }
            }
            .frame(height: Layout.plotHeight, alignment: .bottom)
            VStack(alignment: .leading, spacing: Space.zero) {
                Text(best.map { "\($0)%" } ?? "—").font(TypeStyle.action)
                Text("7-day best").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
            }
        }
    }

    private func scoreSummary(_ day: DailyStats) -> String {
        let value = day.hasEnoughScreenTime ? "\(day.eyeScore) percent, \(day.indexLevel.title)" : "Available after 15 minutes of work or a break event"
        let taken = day.totalBreaksScheduled > 0 ? compliance(day) : "No break events"
        var label = "Screen score, \(value). Breaks taken, \(taken)."
        if settings.statsFlankStyle == .sparkline {
            let days = week
            let scores = days.map { $0.hasEnoughScreenTime ? "\($0.eyeScore) percent" : "No score" }
            label += " Seven daily scores, " + scores.joined(separator: ", ") + "."
            if let best = days.filter(\.hasEnoughScreenTime).map(\.eyeScore).max() {
                label += " 7-day best, \(best) percent."
            }
        } else if settings.statsFlankStyle == .legend {
            label += " \(day.overtimeIntervalsCount) late."
        }
        return label
    }

    private func marker(_ title: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: Space.small) {
            Image(systemName: symbol).font(TypeStyle.caption).foregroundStyle(color)
                .frame(width: Space.regular).accessibilityHidden(true)
            Text(title).font(TypeStyle.action)
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(spacing: Space.tight) {
            Text(value).font(TypeStyle.heading).monospacedDigit()
            Text(label).font(TypeStyle.caption).foregroundStyle(appearance.secondary)
        }
        .lineLimit(1).minimumScaleFactor(Layout.minimumScale).frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value == "—" ? "No data" : value.replacingOccurrences(of: " / ", with: " of "))")
        .accessibilityAddTraits(.isStaticText)
    }

    // The popover has a fixed height. The larger Settings guide retains its own layout.
    private func scoreGuide(_ day: DailyStats) -> some View {
        VStack(alignment: .leading, spacing: Space.small) {
            HStack(spacing: Space.small) {
                Text("How your score works").font(TypeStyle.heading).accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.zero)
                icon("xmark", "Close score guide") {
                    HapticFeedbackService.shared.buttonTap()
                    vm.showScreenScoreExplainer = false
                }
            }
            guideRow("Screen score", "chart.bar.fill", appearance.scoreMarker,
                     day.hasEnoughScreenTime ? "\(day.eyeScore)%" : "—",
                     "Each day starts at 100 points.")
            guideRow("Breaks taken", "cup.and.saucer", appearance.breakMarker,
                     compliance(day), day.totalBreaksScheduled > 0
                        ? "\(day.breaksCompleted) of \(day.totalBreaksScheduled) taken · +3 points each"
                        : "No breaks yet · +3 points per break")
            guideRow("Iris in Bloom", "leaf.fill", appearance.habitMarker,
                     "\(BloomStage(day).count) / 8", "The first 8 habits can restore 1 point each.")
            VStack(alignment: .leading, spacing: Space.tight) {
                Text("Skipping costs 4 points in advance or 5 during a break.")
                Text("First snooze free, then −2 points each.")
                Text("−2 at 45 minutes without a break, then every 15 min.")
            }
            .font(TypeStyle.caption)
            .foregroundStyle(appearance.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(appearance.separator).frame(height: appearance.lineWidth) }
        }
    }

    private func guideRow(_ title: String, _ symbol: String, _ color: Color,
                          _ value: String, _ detail: String) -> some View {
        HStack(spacing: Space.small) {
            VStack(alignment: .leading, spacing: Space.tight) {
                marker(title, symbol, color)
                Text(detail).font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    .padding(.leading, Space.large)
            }
            Spacer(minLength: Space.zero)
            Text(value).font(TypeStyle.heading).monospacedDigit()
        }
        .frame(height: Space.wide)
        .accessibilityElement(children: .combine)
    }

    private func calendar(_ report: MonthStatsReport) -> some View {
        let cal = POSIXDateFormatters.gregorianCalendar
        let date = cal.date(from: DateComponents(year: report.year, month: report.month, day: 1)) ?? Date()
        let leading = cal.component(.weekday, from: date) - 1
        let columns = Layout.daysPerWeek
        let weeks = (leading + report.dailyStats.count + columns - 1) / columns
        return VStack(spacing: Space.small) {
            HStack(spacing: Space.small) {
                stepper(report.monthTitle, monthly: true)
                Button {
                    vm.resetNavigation(tab: "Stats")
                } label: {
                    Text("Today").font(TypeStyle.action).foregroundStyle(appearance.accent)
                        .padding(.horizontal, Space.small).frame(height: Layout.dateTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PanelNavigationStyle(appearance: appearance))
                icon("xmark", "Back to daily stats") { vm.showMonthCalendarView = false }
            }
            HStack(spacing: Space.zero) {
                metric("Avg score", report.overallIndexLevel == .notEnoughData ? "—" : "\(report.averageEyeScore)%")
                metric("Active time", report.formattedTotalWorkTime)
                metric("Breaks", "\(report.totalBreaksCompleted)")
                metric("Habits", "\(report.totalWellnessCompleted)")
            }
            .frame(height: Layout.monthMetrics)
            VStack(spacing: Space.tight) {
                HStack(spacing: Space.tight) {
                    ForEach(["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"], id: \.self) { title in
                        Text(title).font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: Layout.weekday)
                .accessibilityHidden(true)
                ForEach(0..<weeks, id: \.self) { row in
                    HStack(spacing: Space.tight) {
                        ForEach(0..<columns, id: \.self) { column in
                            let index = row * columns + column - leading
                            if report.dailyStats.indices.contains(index) {
                                dayButton(report, index: index)
                            } else {
                                IrisDesign.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }

    private func dayButton(_ report: MonthStatsReport, index: Int) -> some View {
        let day = report.dailyStats[index]
        let offset = PopoverViewModel.dayOffsetFromToday(year: report.year, month: report.month, day: index + 1) ?? 1
        let count = day.breaksCompleted == 1 ? "1 break" : "\(day.breaksCompleted) breaks"
        let detail = day.hasEnoughScreenTime ? "\(day.eyeScore)% · \(count)" : "No score"
        let selected = offset == vm.selectedDateOffset
        let shape = RoundedRectangle(cornerRadius: IrisDesign.Radius.small, style: .continuous)
        return Button {
            vm.selectedDateOffset = offset
            vm.showMonthCalendarView = false
        } label: {
            Text("\(index + 1)").font(offset == 0 ? TypeStyle.action : TypeStyle.caption).monospacedDigit()
                .foregroundStyle(offset > 0 ? appearance.unavailable : appearance.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(appearance.dayFill(day.indexLevel), in: shape)
                .overlay(shape.strokeBorder(selected ? appearance.accent : IrisDesign.clear, lineWidth: appearance.lineWidth))
                .contentShape(Rectangle())
        }
        .buttonStyle(PanelNavigationStyle(appearance: appearance)).disabled(offset > 0)
        .accessibilityLabel("\(day.dateString), \(offset > 0 ? "Upcoming day" : detail)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(offset > 0 ? "Upcoming day" : detail)
    }
}
