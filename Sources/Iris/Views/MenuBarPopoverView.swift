import SwiftUI
import AppKit
import Combine

public final class PopoverViewModel: ObservableObject {
    public static let shared = PopoverViewModel()

    @Published public var selectedTab: String = "Now" {
        didSet {
            if selectedTab == "Stats" && oldValue != "Stats" {
                openCount &+= 1
                showIdentityRankChart = false
            } else if selectedTab == "Now" && oldValue != "Now" {
                showScreenScoreExplainer = false
                showMonthCalendarView = false
            }
        }
    }
    @Published public var selectedDateOffset: Int = 0  // 0 = today, -1 = yesterday
    @Published public var showScreenScoreExplainer: Bool = false
    @Published public var showIdentityRankChart: Bool = false
    @Published public var showMonthCalendarView: Bool = false
    @Published public var selectedCalendarMonthDate: Date = Date()
    @Published public var isPanelOpen: Bool = false
    @Published public var openCount: Int = 0
    @Published public var breakCompletionBlinkToken: Int = 0
    @Published public var lastBreakCompletedAt: Date? = nil
    private var cancellables = Set<AnyCancellable>()

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = POSIXDateFormatters.gregorianCalendar
        f.dateFormat = "MMM d"
        return f
    }()

    public init() {
        NotificationCenter.default.publisher(for: .irisBreakCompleted)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.lastBreakCompletedAt = Date()
                self?.breakCompletionBlinkToken &+= 1
            }
            .store(in: &cancellables)
    }

    public func dateTitle(for offset: Int) -> String {
        if offset == 0 {
            return "Today's Screen Score"
        } else if offset == -1 {
            return "Yesterday's Screen Score"
        } else {
            let targetDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
            return "\(Self.monthDayFormatter.string(from: targetDate))'s Screen Score"
        }
    }

    public func shortDateTitle(for offset: Int) -> String {
        if offset == 0 {
            return "Today"
        } else if offset == -1 {
            return "Yesterday"
        } else {
            let targetDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
            return Self.monthDayFormatter.string(from: targetDate)
        }
    }

    public static func dayOffsetFromToday(year: Int, month: Int, day: Int, referenceDate: Date = Date()) -> Int? {
        let cal = POSIXDateFormatters.gregorianCalendar
        let todayStart = cal.startOfDay(for: referenceDate)
        guard let target = cal.date(from: DateComponents(year: year, month: month, day: day)) else {
            return nil
        }
        return cal.dateComponents([.day], from: todayStart, to: target).day
    }

    public var canStepCalendarMonthForward: Bool {
        let cal = POSIXDateFormatters.gregorianCalendar
        let selComps = cal.dateComponents([.year, .month], from: selectedCalendarMonthDate)
        let nowComps = cal.dateComponents([.year, .month], from: Date())
        guard let sy = selComps.year, let sm = selComps.month, let ny = nowComps.year, let nm = nowComps.month else {
            return false
        }
        return (sy < ny) || (sy == ny && sm < nm)
    }

    public func stepCalendarMonth(_ delta: Int) {
        let cal = POSIXDateFormatters.gregorianCalendar
        guard let next = cal.date(byAdding: .month, value: delta, to: selectedCalendarMonthDate) else { return }
        let nextComps = cal.dateComponents([.year, .month], from: next)
        let nowComps = cal.dateComponents([.year, .month], from: Date())
        if let ny = nowComps.year, let nm = nowComps.month,
           let ty = nextComps.year, let tm = nextComps.month,
           (ty > ny || (ty == ny && tm > nm)) {
            selectedCalendarMonthDate = Date()
        } else {
            selectedCalendarMonthDate = next
        }
    }

    public var canStepDayForward: Bool {
        selectedDateOffset < 0
    }

    public func stepDayBackward() {
        selectedDateOffset -= 1
    }

    public func stepDayForward() {
        guard canStepDayForward else { return }
        selectedDateOffset += 1
    }

    func resetNavigation(tab: String = "Now") {
        selectedTab = tab
        selectedDateOffset = 0
        selectedCalendarMonthDate = Date()
        showMonthCalendarView = false
        showIdentityRankChart = false
        showScreenScoreExplainer = false
    }

    public func triggerOpenAnimation() {
        openCount &+= 1
    }
}

// Native macOS Hardware Visual Effect Blur matching NSMenu / Macs Fan Control
public struct VisualEffectBlur: NSViewRepresentable {
    public var material: NSVisualEffectView.Material = .menu
    public var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    public var state: NSVisualEffectView.State = .active
    public var cornerRadius: CGFloat = IrisDesign.legacyBlurRadius
    public var alpha: CGFloat = 1.0

    public init(
        material: NSVisualEffectView.Material = .menu,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active,
        cornerRadius: CGFloat = IrisDesign.legacyBlurRadius,
        alpha: CGFloat = 1.0
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
        self.cornerRadius = cornerRadius
        self.alpha = alpha
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = true
        view.alphaValue = alpha
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.layer?.cornerRadius = cornerRadius
        nsView.layer?.masksToBounds = true
        nsView.alphaValue = alpha
    }
}

// MARK: - Next Break Ring Pure Presentation Helpers
public struct NextBreakRingPresentation {
    public static func progress(timeRemaining: TimeInterval, totalInterval: TimeInterval) -> CGFloat {
        let safeTotal = max(1.0, totalInterval)
        let clampedRemaining = max(0.0, timeRemaining)
        let ratio = 1.0 - (clampedRemaining / safeTotal)
        return CGFloat(min(1.0, max(0.0, ratio)))
    }

    public static func formattedBreakDuration(_ duration: TimeInterval) -> String {
        let totalSeconds = max(1, Int(duration.rounded()))
        if totalSeconds < 60 {
            return "\(totalSeconds) s"
        }
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if seconds == 0 {
            return "\(minutes) m"
        }
        return "\(minutes) m \(seconds) s"
    }

    public static func breakTypeCaption(for breakType: BreakType, settings: AppSettings) -> String {
        breakTypeCaption(
            for: breakType,
            shortBreakDuration: settings.shortBreakDuration,
            longBreakDuration: settings.longBreakDuration
        )
    }

    public static func breakTypeCaption(
        for breakType: BreakType,
        shortBreakDuration: TimeInterval,
        longBreakDuration: TimeInterval
    ) -> String {
        switch breakType {
        case .shortBreak:
            return "Short break · \(formattedBreakDuration(shortBreakDuration))"
        case .longBreak:
            return "Long break · \(formattedBreakDuration(longBreakDuration))"
        case .custom(let duration, let title):
            return "\(title) · \(formattedBreakDuration(duration))"
        }
    }

    public static func accessibleBreakTypeLabel(for breakType: BreakType, settings: AppSettings) -> String {
        switch breakType {
        case .shortBreak:
            return "Short break, \(accessibleDuration(seconds: Int(settings.shortBreakDuration.rounded())))"
        case .longBreak:
            return "Long break, \(accessibleDuration(seconds: Int(settings.longBreakDuration.rounded())))"
        case .custom(let duration, let title):
            return "\(title), \(accessibleDuration(seconds: Int(duration.rounded())))"
        }
    }

    public static func accessibleCountdownLabel(secondsRemaining: TimeInterval, state: AppState) -> String {
        let spoken = accessibleDuration(seconds: max(0, Int(secondsRemaining)))
        switch state {
        case .working:
            return "Next break in \(spoken)"
        case .paused(let reason):
            if let reason, !reason.isEmpty {
                return "Paused: \(reason), \(spoken) remaining"
            }
            return "Paused, \(spoken) remaining"
        case .idle:
            return "Idle, \(spoken) remaining"
        case .inBreak(let type):
            return "\(type.title) in progress, \(spoken) remaining"
        }
    }

    public static func accessibleDuration(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        if mins > 0 && secs > 0 {
            let minUnit = mins == 1 ? "minute" : "minutes"
            let secUnit = secs == 1 ? "second" : "seconds"
            return "\(mins) \(minUnit) \(secs) \(secUnit)"
        } else if mins > 0 {
            let minUnit = mins == 1 ? "minute" : "minutes"
            return "\(mins) \(minUnit)"
        } else {
            let secUnit = secs == 1 ? "second" : "seconds"
            return "\(secs) \(secUnit)"
        }
    }
}

enum PanelLayout {
    static let size = IrisDesign.Now.panel
}

public struct MenuBarPopoverView: View {
    @ObservedObject var vm: PopoverViewModel
    // Keep the last visible stage while a closed panel has no active subscriptions.
    @StateObject private var bloomMemory: BloomMemory

    let settings: AppSettings
    let timer: TimerManager
    let stats: StatsManager

    public init(vm: PopoverViewModel = .shared, settings: AppSettings = .shared, timer: TimerManager = .shared, stats: StatsManager = .shared) {
        self.vm = vm
        self.settings = settings
        self.timer = timer
        self.stats = stats
        _bloomMemory = StateObject(wrappedValue: BloomMemory(stats.todayStats))
    }

    public var body: some View {
        Group {
            // Remove timer subscriptions and both canvases when hidden.
            if vm.isPanelOpen {
                PanelContent(vm: vm, settings: settings, timer: timer, stats: stats, bloomMemory: bloomMemory)
            } else {
                IrisDesign.clear
            }
        }
        .frame(width: PanelLayout.size.width, height: PanelLayout.size.height)
    }
}

private struct PanelContent: View {
    @ObservedObject var vm: PopoverViewModel
    @ObservedObject var settings: AppSettings
    let timer: TimerManager
    let stats: StatsManager
    let bloomMemory: BloomMemory
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let appearance = IrisDesign.Appearance(
            dark: scheme == .dark, theme: settings.colorTheme, increasedContrast: contrast == .increased,
            reduceTransparency: reduceTransparency, reduceMotion: reduceMotion
        )
        if vm.selectedTab == "Now" && !vm.showIdentityRankChart {
            NowPanel(vm: vm, timer: timer, settings: settings, stats: stats, appearance: appearance)
        } else {
            PanelStats(vm: vm, settings: settings, stats: stats, timer: timer,
                       appearance: appearance, bloomMemory: bloomMemory)
        }
    }
}

struct PanelToolbar: View {
    private typealias Layout = IrisDesign.Now
    private typealias Space = IrisDesign.Space
    let vm: PopoverViewModel
    let timer: TimerManager
    let settings: AppSettings
    let appearance: IrisDesign.Appearance
    var calendar: (() -> Void)?

    var body: some View {
        HStack(spacing: Space.tight) {
            if let calendar {
                Button(action: calendar) {
                    Image(systemName: "calendar")
                        .font(IrisDesign.Icon.toolbar)
                        .frame(width: Layout.header, height: Layout.header)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PanelNavigationStyle(appearance: appearance))
                .accessibilityLabel("Monthly calendar")
                .help("Monthly calendar")
            }
            Button {
                MenuBarManager.shared.openSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(IrisDesign.Icon.toolbar)
                    .frame(width: Layout.header, height: Layout.header)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PanelNavigationStyle(appearance: appearance))
            .keyboardShortcut(",", modifiers: .command)
            .accessibilityLabel("Settings")
            .help("Settings")
            PanelMenu(vm: vm, timer: timer, settings: settings)
        }
        .padding(.horizontal, Space.tight)
        .modifier(IrisDesign.Glass(shape: IrisDesign.Radius.capsule, role: .toolbar, appearance: appearance))
    }
}

struct PanelActionStyle: ButtonStyle {
    let appearance: IrisDesign.Appearance
    let primary: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = primary ? appearance.onAccent : (enabled ? appearance.primary : appearance.secondary)
        configuration.label
            .foregroundStyle(ink)
            .modifier(IrisDesign.Glass(shape: IrisDesign.Radius.capsule, role: primary ? .prominent : .popoverAction,
                                       appearance: appearance))
            .overlay {
                if configuration.isPressed {
                    IrisDesign.Radius.capsule.fill(appearance.press).allowsHitTesting(false)
                }
            }
            .animation(appearance.motion(IrisDesign.Motion.press), value: configuration.isPressed)
    }
}

struct PanelNavigationStyle: ButtonStyle {
    let appearance: IrisDesign.Appearance
    private final class Hover: ObservableObject { @Published var active = false }
    @StateObject private var hover = Hover()

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if configuration.isPressed || hover.active {
                    RoundedRectangle(cornerRadius: IrisDesign.Radius.small, style: .continuous)
                        .fill(configuration.isPressed ? appearance.press : appearance.hover)
                }
            }
            .animation(appearance.motion(IrisDesign.Motion.press), value: configuration.isPressed)
            .animation(appearance.motion(IrisDesign.Motion.hover), value: hover.active)
            .onHover { hover.active = $0 }
    }
}

struct PanelMenu: View {
    @ObservedObject var vm: PopoverViewModel
    @ObservedObject var timer: TimerManager
    @ObservedObject var settings: AppSettings

    var body: some View {
        let target = IrisDesign.Now.header
        Menu {
            if timer.state == .working {
                Menu("Pause timer") {
                    ForEach([15, 30, 60], id: \.self) { minutes in
                        Button("For \(minutes) minutes") { timer.pause(duration: Double(minutes * 60)) }
                    }
                    Button("Until I resume") { timer.pause() }
                }
                if settings.discipline != .strict {
                    Button("Skip next break (−4 points)") { timer.advanceSkipUpcomingBreak() }
                }
            }
            if !timer.isTakingBreak {
                Button(timer.isWorkModeActive ? "Stop Iris" : "Start Iris") { timer.toggleWorkMode() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
            }
            Divider()
            Button("View stats") { vm.resetNavigation(tab: "Stats") }
            Button("Identity ranks") {
                vm.resetNavigation()
                vm.showIdentityRankChart = true
            }
            Toggle("Show timer in menu bar", isOn: $settings.showMenuBarTimer)
            Toggle("Protect streak on days off", isOn: $settings.isCrunchPauseEnabled)
            Menu("Reset history") {
                Button("Reset today…") { MenuBarManager.shared.resetTodayStatsFromMenu() }
                Button("Reset all history…") { MenuBarManager.shared.resetAllStatsFromMenu() }
            }
            Divider()
            Button("About Iris") { MenuBarManager.shared.openSettingsTab(section: .about) }
            Button("Help") { MenuBarManager.shared.openDocs() }
            #if !IRIS_SANDBOX
            Button("View latest release…") { MenuBarManager.shared.openReleases() }
            #endif
            Divider()
            Button("Quit Iris") { MenuBarManager.shared.quitApp() }.keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis").font(IrisDesign.Icon.toolbar)
                .frame(width: target, height: target).contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More options")
        .help("More options")
    }
}

struct TimerReadout: Equatable {
    let heading: String
    let time: String
    let caption: String
    let spoken: String
    let progress: CGFloat

    init(timer: TimerManager, settings: AppSettings) {
        let remaining = timer.isWorkModeActive || timer.isTakingBreak ? timer.timeRemaining : settings.shortBreakInterval
        let seconds = max(0, Int(ceil(remaining)))
        let type = timer.isWorkModeActive ? timer.nextBreakType : .shortBreak
        let detail = NextBreakRingPresentation.breakTypeCaption(for: type, settings: settings)
        time = String(format: "%02d:%02d", seconds / 60, seconds % 60)
        let total = timer.isTakingBreak ? timer.currentBreakDuration : timer.currentWorkInterval
        progress = NextBreakRingPresentation.progress(timeRemaining: remaining, totalInterval: total)
        let countdown = NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: Double(seconds), state: timer.state)
        switch timer.state {
        case .inBreak(let active):
            heading = "On a break"
            caption = active.title
            spoken = countdown
        case .idle where !timer.isWorkModeActive:
            heading = "Timer off"
            caption = detail
            spoken = "Timer off. Start a \(NextBreakRingPresentation.accessibleDuration(seconds: seconds)) interval. \(detail)"
        case .idle:
            heading = "Idle"
            caption = "Resumes on activity"
            spoken = countdown
        case .paused(let reason):
            heading = "Paused"
            if let end = timer.resumeDate {
                caption = "Resumes at \(end.formatted(date: .omitted, time: .shortened))"
            } else {
                caption = reason ?? "Until you resume"
            }
            spoken = "\(countdown). \(caption)"
        case .working:
            heading = timer.isGraceWaitingForTyping ? "Finishing up" : "Next break in"
            caption = detail
            spoken = timer.isGraceWaitingForTyping ? "Waiting for a pause in typing" : "\(countdown). \(NextBreakRingPresentation.accessibleBreakTypeLabel(for: type, settings: settings))"
        }
    }
}
