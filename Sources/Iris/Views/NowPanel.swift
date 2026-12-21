import SwiftUI

struct NowPanel: View {
    private typealias Layout = IrisDesign.Now
    private typealias Space = IrisDesign.Space
    private typealias Typography = IrisDesign.Typography
    private typealias Icon = IrisDesign.Icon

    @ObservedObject var vm: PopoverViewModel
    @ObservedObject var timer: TimerManager
    @ObservedObject var settings: AppSettings
    @ObservedObject var stats: StatsManager
    let appearance: IrisDesign.Appearance
    private final class Wing: ObservableObject { @Published var unfolded = false }
    @StateObject private var wing = Wing()

    var body: some View {
        let display = TimerReadout(timer: timer, settings: settings)
        let shape = RoundedRectangle(cornerRadius: IrisDesign.Radius.popover, style: .continuous)
        VStack(spacing: Space.regular) {
            VStack(spacing: Space.small) {
                header.frame(height: Layout.header)
                readout(display).frame(height: Layout.flightHeight)
            }
            actionRow
            summary
        }
        .padding(.horizontal, Space.regular)
        .padding(.vertical, Layout.verticalInset)
        .frame(width: Layout.panel.width, height: Layout.panel.height)
        .font(Typography.body)
        .symbolRenderingMode(.monochrome)
        .foregroundStyle(appearance.primary)
        .background {
            shape.fill(RadialGradient(colors: [appearance.flightWash, IrisDesign.clear],
                                      center: .trailing, startRadius: Space.zero, endRadius: Layout.panel.width))
        }
        .background(IrisDesign.clear.modifier(IrisDesign.Glass(shape: shape, role: .popover, appearance: appearance)))
    }

    private var header: some View {
        HStack(spacing: Space.small) {
            Image(nsImage: MenuBarManager.panelEmblem)
                .renderingMode(.template)
                .foregroundStyle(appearance.accent)
                .accessibilityHidden(true)
            Text("Iris").font(Typography.heading)
            Spacer(minLength: Space.small)
            PanelToolbar(vm: vm, timer: timer, settings: settings, appearance: appearance)
        }
    }

    private func readout(_ display: TimerReadout) -> some View {
        ViewThatFits(in: .horizontal) {
            if !appearance.increasedContrast {
                digits(display)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.trailing, Layout.artworkWidth + Space.regular)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: Layout.readout)
                    .padding(.bottom, Space.regular + Layout.track)
                    .background {
                        PaperFlight(appearance: appearance,
                                    active: timer.isWorkModeActive || timer.isTakingBreak,
                                    progress: display.progress,
                                    unfold: appearance.reduceMotion || wing.unfolded ? 1 : 0)
                            .onAppear {
                                withAnimation(appearance.motion(IrisDesign.Motion.unfold)) {
                                    wing.unfolded = true
                                }
                            }
                            .animation(appearance.motion(IrisDesign.Motion.transition), value: display.progress)
                    }
            }
            // Long messages and Increase Contrast keep the whole row for text.
            VStack(spacing: Space.regular) {
                digits(display)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: Layout.readout)
                progress(display.progress)
            }
        }
        .accessibilityRepresentation { Text(display.spoken) }
    }

    private func digits(_ display: TimerReadout) -> some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            Text(display.heading).foregroundStyle(appearance.secondary)
            Text(display.time)
                .font(Typography.display)
                .lineLimit(1)
                .minimumScaleFactor(Layout.minimumDigitScale)
            Text(display.caption)
                .font(Typography.caption)
                .foregroundStyle(appearance.secondary)
                .multilineTextAlignment(.leading)
                .help(display.caption)
        }
    }

    private func progress(_ fraction: CGFloat) -> some View {
        GeometryReader { geo in
            IrisDesign.Radius.capsule.fill(appearance.track)
                .overlay(alignment: .leading) {
                    if timer.isWorkModeActive || timer.isTakingBreak {
                        IrisDesign.Radius.capsule.fill(appearance.progressInk)
                            .frame(width: geo.size.width * fraction)
                            .animation(appearance.motion(IrisDesign.Motion.transition), value: fraction)
                    }
                }
        }
        .frame(height: Layout.track)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var actionRow: some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), !appearance.opaque {
            GlassEffectContainer(spacing: Space.zero) { actions }
        } else {
            actions
        }
        #else
        actions
        #endif
    }

    @ViewBuilder private var actions: some View {
        switch timer.state {
        case .inBreak:
            action("Back to break", symbol: "leaf", primary: true) {
                MenuBarManager.shared.statusPanel?.closePanel()
            }
        case .paused where timer.isMeetingPause:
            action("Smart Pause settings", symbol: "slider.horizontal.3", primary: true) {
                MenuBarManager.shared.openSettingsTab(section: .smartPause)
            }
        case .paused:
            action("Resume timer", symbol: "play", primary: true) { timer.resume() }
        case .idle where !timer.isWorkModeActive:
            action("Start Iris", symbol: "play", primary: true) { timer.startWorkMode() }
        case .working, .idle:
            HStack(spacing: Space.small) {
                action("Take a break", symbol: "leaf", primary: true) {
                    MenuBarManager.shared.statusPanel?.closePanel()
                    timer.triggerBreak(type: timer.nextBreakType)
                }
                if timer.state == .working && settings.discipline != .strict && settings.dailySnoozeLimit > 0 {
                    let count = max(0, settings.dailySnoozeLimit - stats.snoozesUsedToday)
                    action(count > 0 ? "Snooze 5m" : "Limit reached", symbol: "clock") {
                        timer.snoozeBreak()
                    }
                    .disabled(count == 0)
                    .help("\(count) snoozes left today")
                    .accessibilityLabel("Snooze for five minutes, \(count) left today")
                    .frame(width: Layout.snooze)
                }
            }
        }
    }

    private func action(_ title: String, symbol: String, primary: Bool = false, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: Space.small) {
                Image(systemName: symbol).font(Icon.inline).accessibilityHidden(true)
                Text(title).font(Typography.action)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Layout.button)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelActionStyle(appearance: appearance, primary: primary))
    }

    private var summary: some View {
        let count = stats.todayStats.breaksCompleted
        let goal = settings.dailyBreakGoal
        return Button {
            vm.resetNavigation(tab: "Stats")
        } label: {
            HStack(spacing: Space.small) {
                if goal > 0 && goal <= Layout.maxDots && !appearance.increasedContrast {
                    HStack(spacing: Space.tight) {
                        ForEach(0..<goal, id: \.self) { index in
                            Circle()
                                .fill(index < count ? appearance.accent : appearance.track)
                                .frame(width: Layout.dot, height: Layout.dot)
                        }
                    }
                    .accessibilityHidden(true)
                } else {
                    Image(systemName: count >= goal ? "checkmark.circle" : "chart.bar")
                        .font(Icon.inline)
                        .foregroundStyle(appearance.accent)
                }
                Text("\(count) of \(goal) breaks today")
                    .font(Typography.caption)
                    .foregroundStyle(appearance.secondary)
                Spacer(minLength: Space.tight)
                Text("Stats")
                Image(systemName: "chevron.right").font(Icon.inline).foregroundStyle(appearance.secondary)
            }
            .font(Typography.action)
            .frame(maxWidth: .infinity)
            .frame(height: Layout.summary)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelNavigationStyle(appearance: appearance))
        .overlay(alignment: .top) {
            Rectangle().fill(appearance.separator).frame(height: appearance.lineWidth)
                .allowsHitTesting(false)
        }
        .accessibilityLabel("View stats. \(count) of \(goal) breaks today")
    }
}
