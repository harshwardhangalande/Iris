import SwiftUI
import AppKit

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
    @Published public var openCount: Int = 0
    @Published public var petReactionText: String? = nil
    @Published public var isPetCelebrating: Bool = false
    @Published public var petSceneMood: MascotMood? = nil
    @Published public var petSceneActionKind: String? = nil
    private var petResetWorkItem: DispatchWorkItem?
    private var sceneWorkItems: [DispatchWorkItem] = []
    private var hasShownSessionArrivalSpeech: Bool = false

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = POSIXDateFormatters.gregorianCalendar
        f.dateFormat = "MMM d"
        return f
    }()

    public init() {}

    public func triggerPetReaction(character: MascotCharacter, eyeScore: Int, streakDays: Int) {
        HapticFeedbackService.shared.buttonTap()
        AudioPlayerService.shared.playTactilePop()
        MascotAudioCuePlayer.shared.playIfAllowed(event: .tapPet, character: character)
        let delivery = ContextualCopyEngine.shared.deliverPetReaction(
            character: character,
            eyeScore: eyeScore,
            streakDays: streakDays
        )
        presentSpeechDelivery(delivery, character: character, celebrateOnSingleLine: true)
    }

    public func triggerArrivalSpeechIfNeeded(character: MascotCharacter, isWorkModeActive: Bool) {
        guard petReactionText == nil else { return }
        guard StatsManager.shared.lastShieldNotice == nil else { return }
        guard !hasShownSessionArrivalSpeech else { return }
        hasShownSessionArrivalSpeech = true

        let stats = StatsManager.shared
        let situation: DialogueSituation
        if stats.daysSinceLastActiveDay >= 2 {
            situation = .returnAfterAbsence
        } else if stats.todayContinuousWorkMinutes >= 40 && isWorkModeActive {
            situation = .longContinuousWork
        } else if DialogueTimeBucket.current() == .lateNightOwl && isWorkModeActive {
            situation = .lateNight
        } else {
            situation = .idleChatter
        }

        if let delivery = ContextualCopyEngine.shared.deliverEvent(situation: situation, character: character, forceSpeak: false) {
            presentSpeechDelivery(delivery, character: character, celebrateOnSingleLine: false)
        }
    }

    public func handleBreakLifecycleSpeech(situation: DialogueSituation, character: MascotCharacter) {
        if let delivery = ContextualCopyEngine.shared.deliverEvent(situation: situation, character: character, forceSpeak: false) {
            presentSpeechDelivery(delivery, character: character, celebrateOnSingleLine: false)
        }
    }

    public func clearTransientSpeech() {
        petResetWorkItem?.cancel()
        petResetWorkItem = nil
        for item in sceneWorkItems { item.cancel() }
        sceneWorkItems.removeAll()
        isPetCelebrating = false
        petReactionText = nil
        petSceneMood = nil
        petSceneActionKind = nil
        hasShownSessionArrivalSpeech = false
    }

    private func presentSpeechDelivery(_ delivery: DialogueDelivery, character: MascotCharacter, celebrateOnSingleLine: Bool) {
        petResetWorkItem?.cancel()
        for item in sceneWorkItems { item.cancel() }
        sceneWorkItems.removeAll()

        let style = CompanionVoiceStyle.forCharacter(character)

        switch delivery {
        case .line(_, let text, _):
            petSceneMood = nil
            petSceneActionKind = nil
            petReactionText = text
            isPetCelebrating = celebrateOnSingleLine
            let work = DispatchWorkItem { [weak self] in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.isPetCelebrating = false
                    self?.petReactionText = nil
                }
            }
            petResetWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + style.displayDuration, execute: work)

        case .scene(_, let steps):
            isPetCelebrating = false
            var elapsed: TimeInterval = 0
            for (index, step) in steps.enumerated() {
                elapsed += (index == 0 ? 0 : max(0.8, step.delaySeconds))
                let item = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.petReactionText = step.text
                    self.petSceneMood = CompanionVoiceStyle.mood(for: step.emote)
                    self.petSceneActionKind = step.actionKind
                }
                sceneWorkItems.append(item)
                DispatchQueue.main.asyncAfter(deadline: .now() + elapsed, execute: item)
            }
            let clearWork = DispatchWorkItem { [weak self] in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.isPetCelebrating = false
                    self?.petReactionText = nil
                    self?.petSceneMood = nil
                    self?.petSceneActionKind = nil
                }
            }
            petResetWorkItem = clearWork
            DispatchQueue.main.asyncAfter(deadline: .now() + elapsed + style.displayDuration, execute: clearWork)
        }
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

    public func triggerOpenAnimation() {
        openCount &+= 1
    }
}

// Native macOS Hardware Visual Effect Blur matching NSMenu / Macs Fan Control
public struct VisualEffectBlur: NSViewRepresentable {
    public var material: NSVisualEffectView.Material = .menu
    public var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    public var state: NSVisualEffectView.State = .active
    public var cornerRadius: CGFloat = 14
    public var alpha: CGFloat = 1.0

    public init(
        material: NSVisualEffectView.Material = .menu,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active,
        cornerRadius: CGFloat = 14,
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

// Mathematically bounded semicircle arc shape that never overflows its bounding frame
struct RainbowArc: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        return p
    }
}

// Sleek capsule shape with top speech-bubble notch pointing to rainbow arc
struct SpeechBubbleNotchShape: Shape {
    var cornerRadius: CGFloat = 13
    var notchWidth: CGFloat = 14
    var notchHeight: CGFloat = 5

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = cornerRadius
        let nw = notchWidth
        let nh = notchHeight

        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX - nw / 2, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY - nh))
        p.addLine(to: CGPoint(x: rect.midX + nw / 2, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))

        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

// MARK: - Animated Score Number (Real-time count up)
struct AnimatedScoreText: View, Animatable {
    var score: Double
    var isDark: Bool

    var animatableData: Double {
        get { score }
        set { score = newValue }
    }

    var body: some View {
        let displayScore = min(100, max(0, Int(score.rounded())))
        Text("\(displayScore)%")
            .font(.system(size: 13.5, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(isDark ? .white : .black)
    }
}

// MARK: - Rainbow Gauge View Model
public final class RainbowGaugeViewModel: ObservableObject {
    @Published public var outerProgress: CGFloat = 0.0
    @Published public var middleProgress: CGFloat = 0.0
    @Published public var innerProgress: CGFloat = 0.0
    @Published public var animatedScore: Double = 0.0

    private var lastSeenOpenCount: Int = -1

    public init() {}

    @MainActor
    public func handleUpdate(
        targetOuter: CGFloat,
        targetMiddle: CGFloat,
        targetInner: CGFloat,
        targetScore: Double,
        openCount: Int,
        dateOffset: Int,
        reduceMotion: Bool,
        isPlayful: Bool
    ) {
        if reduceMotion {
            outerProgress = targetOuter
            middleProgress = targetMiddle
            innerProgress = targetInner
            animatedScore = targetScore
            lastSeenOpenCount = openCount
            return
        }

        let isEntrance = (openCount != lastSeenOpenCount)
        lastSeenOpenCount = openCount

        let spring = isPlayful
            ? Animation.spring(response: 0.68, dampingFraction: 0.74)
            : Animation.easeInOut(duration: 0.55)

        if isEntrance {
            outerProgress = 0.0
            middleProgress = 0.0
            innerProgress = 0.0
            animatedScore = 0.0

            withAnimation(spring) {
                outerProgress = targetOuter
                animatedScore = targetScore
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                withAnimation(spring) {
                    self?.middleProgress = targetMiddle
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
                withAnimation(spring) {
                    self?.innerProgress = targetInner
                }
            }
        } else {
            withAnimation(spring) {
                outerProgress = targetOuter
                middleProgress = targetMiddle
                innerProgress = targetInner
                animatedScore = targetScore
            }
        }
    }
}

// MARK: - Animated Multi-Arc Rainbow Gauge
public struct AnimatedRainbowGaugeView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var vm = RainbowGaugeViewModel()

    let currentDisplayStats: DailyStats
    let isDark: Bool
    let primaryText: Color
    let openCount: Int
    let dateOffset: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        currentDisplayStats: DailyStats,
        isDark: Bool,
        primaryText: Color,
        openCount: Int,
        dateOffset: Int
    ) {
        self.currentDisplayStats = currentDisplayStats
        self.isDark = isDark
        self.primaryText = primaryText
        self.openCount = openCount
        self.dateOffset = dateOffset
    }

    private var targetOuter: CGFloat {
        currentDisplayStats.hasEnoughScreenTime ? CGFloat(currentDisplayStats.eyeScore) / 100.0 : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetMiddle: CGFloat {
        currentDisplayStats.hasEnoughScreenTime ? CGFloat(currentDisplayStats.breakComplianceRatio) : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetInner: CGFloat {
        currentDisplayStats.hasEnoughScreenTime ? CGFloat(currentDisplayStats.wellnessRatio) : (timerManager.isWorkModeActive ? 0.0 : 1.0)
    }

    private var targetScore: Double {
        currentDisplayStats.hasEnoughScreenTime ? Double(currentDisplayStats.eyeScore) : 0.0
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            // Background tracks (faint translucent tracks showing complete semicircle)
            RainbowArc(radius: 56)
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
            RainbowArc(radius: 45)
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
            RainbowArc(radius: 34)
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))

            // Outer Violet Arc (Screen Score trim)
            RainbowArc(radius: 56)
                .trim(from: 0, to: min(1.0, max(0.0, vm.outerProgress)))
                .stroke(
                    LinearGradient(
                        colors: [PlayfulColor.grape, PlayfulColor.grapeBevel],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                )
                .shadow(
                    color: (settings.uiStyle == .playful && vm.outerProgress > 0.05) ? PlayfulColor.grape.opacity(isDark ? 0.35 : 0.20) : Color.clear,
                    radius: 4, x: 0, y: 0
                )
                .opacity((vm.outerProgress > 0.005 ? 1.0 : 0.0) * (!timerManager.isWorkModeActive && !currentDisplayStats.hasEnoughScreenTime ? 0.40 : 1.0))

            // Middle Amber Arc (Break compliance trim - Option A Warm Hearth Amber)
            RainbowArc(radius: 45)
                .trim(from: 0, to: min(1.0, max(0.0, vm.middleProgress)))
                .stroke(
                    LinearGradient(
                        colors: [PlayfulColor.secondary, PlayfulColor.secondaryBevel],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                )
                .shadow(
                    color: (settings.uiStyle == .playful && vm.middleProgress > 0.05) ? PlayfulColor.secondary.opacity(isDark ? 0.30 : 0.15) : Color.clear,
                    radius: 3, x: 0, y: 0
                )
                .opacity((vm.middleProgress > 0.005 ? 1.0 : 0.0) * (!timerManager.isWorkModeActive && !currentDisplayStats.hasEnoughScreenTime ? 0.40 : 1.0))

            // Inner Sage Emerald Arc (Wellness micro-habits trim - Option A Biophilic Primary)
            RainbowArc(radius: 34)
                .trim(from: 0, to: min(1.0, max(0.0, vm.innerProgress)))
                .stroke(
                    LinearGradient(
                        colors: [PlayfulColor.primary, PlayfulColor.skyBlue],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                )
                .shadow(
                    color: (settings.uiStyle == .playful && vm.innerProgress > 0.05) ? Color(red: 0.10, green: 0.85, blue: 0.80).opacity(isDark ? 0.30 : 0.15) : Color.clear,
                    radius: 3, x: 0, y: 0
                )
                .opacity((vm.innerProgress > 0.005 ? 1.0 : 0.0) * (!timerManager.isWorkModeActive && !currentDisplayStats.hasEnoughScreenTime ? 0.40 : 1.0))

            // Center Display: Clean score percentage when calculated, or "--" placeholder when not available
            if currentDisplayStats.hasEnoughScreenTime {
                AnimatedScoreText(score: vm.animatedScore, isDark: isDark)
                    .padding(.bottom, 5)
            } else {
                Text("--")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(isDark ? Color.white.opacity(0.55) : Color.black.opacity(0.45))
                    .padding(.bottom, 4)
            }
        }
        .frame(width: 124, height: 62)
        .onAppear {
            triggerUpdate()
        }
        .onChange(of: openCount) { _ in
            triggerUpdate()
        }
        .onChange(of: dateOffset) { _ in
            triggerUpdate()
        }
        .onChange(of: currentDisplayStats) { _ in
            triggerUpdate()
        }
    }

    private func triggerUpdate() {
        vm.handleUpdate(
            targetOuter: targetOuter,
            targetMiddle: targetMiddle,
            targetInner: targetInner,
            targetScore: targetScore,
            openCount: openCount,
            dateOffset: dateOffset,
            reduceMotion: reduceMotion,
            isPlayful: settings.uiStyle == .playful
        )
    }
}

public struct MenuBarPopoverView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var vm: PopoverViewModel

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(vm: PopoverViewModel = .shared) {
        self.vm = vm
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    private var primaryText: Color {
        isDark ? .white : .black
    }

    private var secondaryText: Color {
        isDark ? Color.white.opacity(0.65) : Color.black.opacity(0.6)
    }

    private var mutedText: Color {
        isDark ? Color.white.opacity(0.5) : Color.black.opacity(0.45)
    }

    private var iconTint: Color {
        isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.75)
    }

    private var dividerColor: Color {
        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.1)
    }

    private var primaryButtonBg: Color {
        isDark ? Color.white.opacity(0.92) : Color.black.opacity(0.9)
    }

    private var primaryButtonFg: Color {
        isDark ? .black : .white
    }

    private var formattedRemainingTime: String {
        let seconds = Int(timerManager.timeRemaining)
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Navigation Bar (Fixed in place)
            topBar
                .frame(height: 30)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 2)

            // Tab Content Area (Sliding carousel — extra top mask headroom prevents clipping mascot jumps/ears)
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Group {
                        if vm.showIdentityRankChart {
                            IdentityRankChartView(
                                lifetimeActions: stats.lifetimeRestActionsCount,
                                isDark: isDark,
                                compact: true
                            ) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    vm.showIdentityRankChart = false
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                        } else {
                            nowTabView
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)

                    statsTabView
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                }
                .offset(x: vm.selectedTab == "Now" ? 0 : -geo.size.width)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.78),
                    value: vm.selectedTab
                )
            }
            .mask(Rectangle().padding(.top, -22))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 384, height: 296, alignment: .top)
        .background(Color.clear)
        .onAppear {
            if vm.selectedTab == "Now" {
                vm.triggerArrivalSpeechIfNeeded(
                    character: settings.activeMascot,
                    isWorkModeActive: timerManager.isWorkModeActive
                )
            }
        }
        .onChange(of: vm.openCount) { _ in
            if vm.selectedTab == "Now" {
                vm.triggerArrivalSpeechIfNeeded(
                    character: settings.activeMascot,
                    isWorkModeActive: timerManager.isWorkModeActive
                )
            }
        }
        .onDisappear {
            vm.clearTransientSpeech()
        }
        .onReceive(NotificationCenter.default.publisher(for: .irisBreakSkipped)) { _ in
            vm.handleBreakLifecycleSpeech(situation: .breakSkipped, character: settings.activeMascot)
        }
        .onReceive(NotificationCenter.default.publisher(for: .irisBreakSnoozed)) { _ in
            vm.handleBreakLifecycleSpeech(situation: .breakSnoozed, character: settings.activeMascot)
        }
    }

    // MARK: - Top Navigation Bar
    private var topBar: some View {
        HStack {
            // Left: Calendar jump icon tile on Stats tab (symmetric with Settings tile)
            ZStack(alignment: .leading) {
                if vm.selectedTab == "Stats" {
                    Button(action: {
                        HapticFeedbackService.shared.buttonTap()
                        withAnimation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.80)) {
                            vm.showScreenScoreExplainer = false
                            vm.showMonthCalendarView.toggle()
                            if vm.showMonthCalendarView {
                                let cal = POSIXDateFormatters.gregorianCalendar
                                vm.selectedCalendarMonthDate = cal.date(byAdding: .day, value: vm.selectedDateOffset, to: Date()) ?? Date()
                            }
                        }
                    }) {
                        Image(systemName: "calendar")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(vm.showMonthCalendarView ? PlayfulColor.primary : iconTint)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(
                                        vm.showMonthCalendarView
                                            ? PlayfulColor.primary.opacity(0.16)
                                            : (isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.045))
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .strokeBorder(
                                        vm.showMonthCalendarView
                                            ? PlayfulColor.primary.opacity(0.42)
                                            : (isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)),
                                        lineWidth: vm.showMonthCalendarView ? 0.9 : 0.5
                                    )
                            )
                            .contentShape(Rectangle())
                            .scaleEffect(vm.showMonthCalendarView && !reduceMotion ? 1.04 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .help(vm.showMonthCalendarView ? "Close Monthly Calendar" : "View Monthly Insights Calendar")
                    .animation(reduceMotion ? .none : .spring(response: 0.28, dampingFraction: 0.72), value: vm.showMonthCalendarView)
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.88)))
                } else {
                    BuyMeACoffeeButton(style: .popoverTile)
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.88)))
                }
            }
            .frame(width: 88, height: 30, alignment: .leading)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: vm.selectedTab)

            Spacer()

            // Center: Segmented Control [ Now | Stats ] with Continuous Squircle Track
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.20) : Color.black.opacity(0.11))
                    .frame(width: 54, height: 23)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                            .strokeBorder(Color.white.opacity(isDark ? 0.16 : 0.24), lineWidth: 0.5)
                    )
                    .offset(x: vm.selectedTab == "Now" ? 0 : 56)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.30, dampingFraction: 0.74),
                        value: vm.selectedTab
                    )

                HStack(spacing: 2) {
                    tabButton(title: "Now", isSelected: vm.selectedTab == "Now") {
                        vm.selectedTab = "Now"
                    }

                    tabButton(title: "Stats", isSelected: vm.selectedTab == "Stats") {
                        vm.selectedTab = "Stats"
                    }
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.5)
            )

            Spacer()

            // Right: Clean Settings Gear Tile (symmetric with Calendar tile)
            HStack {
                Button(action: {
                    openGearMenu()
                }) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(iconTint)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                .fill(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.045))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                .strokeBorder(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)
                .help("Settings & Quick Actions")
            }
            .frame(width: 88, height: 30, alignment: .trailing)
        }
    }

    private func tabButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: {
            HapticFeedbackService.shared.tabSwitch()
            action()
        }) {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(isSelected ? primaryText : secondaryText)
                .frame(width: 54)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .satisfyingPopOnHover()
    }

    // MARK: - Now Tab (Screenshot 1)
    private var nowTabView: some View {
        VStack(spacing: 0) {
            if !timerManager.isWorkModeActive {
                if settings.uiStyle == .playful {
                    // Playful Stopped State
                    VStack(spacing: 10) {
                        Spacer(minLength: 8)

                        Button(action: {
                            vm.triggerPetReaction(
                                character: settings.activeMascot,
                                eyeScore: stats.todayStats.eyeScore,
                                streakDays: stats.currentStreakDays
                            )
                        }) {
                            IrisMascotView(
                                size: 64,
                                mood: vm.isPetCelebrating ? .celebrating : (vm.petSceneMood ?? .idle),
                                actionKind: vm.isPetCelebrating ? nil : vm.petSceneActionKind
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(settings.activeMascot.name), tap to pet")

                        VStack(spacing: 3) {
                            let voiceStyle = CompanionVoiceStyle.forCharacter(settings.activeMascot)
                            Text(vm.petReactionText ?? "Ready for your workday?")
                                .font(.system(size: vm.petReactionText != nil ? 12.5 : 14, weight: .black, design: .rounded))
                                .foregroundColor(vm.petReactionText != nil ? PlayfulColor.secondary : primaryText)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .padding(.horizontal, 16)
                                .transition(voiceStyle.bubbleTransition(reduceMotion: reduceMotion))
                                .animation(voiceStyle.bubbleAnimation(reduceMotion: reduceMotion), value: vm.petReactionText)
                                .accessibilityLabel(vm.petReactionText.map { "\(settings.activeMascot.name) says: \($0)" } ?? "Ready for your workday?")

                            Text("Start Iris to keep your eyes rested with automated breaks, streaks, and posture check-ins.")
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundColor(secondaryText)
                                .multilineTextAlignment(.center)
                                .lineSpacing(2)
                                .padding(.horizontal, 16)
                        }

                        Button(action: {
                            timerManager.startWorkMode()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 11, weight: .black))
                                Text("START IRIS WORKDAY")
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .tracking(0.6)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.5, horizontalPadding: 16, verticalPadding: 10)
                        .padding(.horizontal, 8)

                        // Feature badges shelf
                        HStack(spacing: 6) {
                            featureBadge(icon: "eye.fill", text: "20-20-20 Rule")
                            featureBadge(icon: "sparkles", text: "5 Mascots")
                            featureBadge(icon: "hand.tap.fill", text: "Haptics")
                        }
                        .padding(.top, 2)

                        Spacer(minLength: 8)
                    }
                } else {
                    // Stopped State (Matches Screenshot 1)
                    VStack(spacing: 12) {
                        Spacer(minLength: 6)

                        ZStack {
                            Circle()
                                .stroke(isDark ? Color.white.opacity(0.4) : Color.black.opacity(0.35), lineWidth: 2)
                                .frame(width: 28, height: 28)

                            Circle()
                                .fill(isDark ? Color.white.opacity(0.7) : Color.black.opacity(0.65))
                                .frame(width: 8, height: 8)
                        }

                        Text("Start Iris to enable screen breaks and\nwellness reminders")
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundColor(secondaryText)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                            .padding(.horizontal, 20)

                        Button(action: {
                            HapticFeedbackService.shared.buttonTap()
                            timerManager.startWorkMode()
                        }) {
                            Text("Start Iris")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(primaryButtonFg)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(primaryButtonBg)
                                )
                        }
                        .buttonStyle(.plain)
                        .satisfyingPopOnHover()
                        .padding(.horizontal, 16)

                        Spacer(minLength: 10)
                    }
                }

            } else {
                if settings.uiStyle == .playful {
                    // Playful Running Active State: Symmetrically spaced with uniform padding & mascot headroom
                    VStack(spacing: 0) {
                        Spacer().frame(height: 8)

                        // 1. Companion + Live Countdown Timer (Click mascot to pet!)
                        HStack(spacing: 13) {
                            Button(action: {
                                vm.triggerPetReaction(
                                    character: settings.activeMascot,
                                    eyeScore: stats.todayStats.eyeScore,
                                    streakDays: stats.currentStreakDays
                                )
                            }) {
                                IrisMascotView(
                                    size: 58,
                                    mood: vm.isPetCelebrating ? .celebrating : (vm.petSceneMood ?? .idle),
                                    actionKind: vm.isPetCelebrating ? nil : vm.petSceneActionKind
                                )
                            }
                            .buttonStyle(.plain)
                            .help("Tap to pet \(settings.activeMascot.name)")
                            .accessibilityLabel("\(settings.activeMascot.name), tap to pet")

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .center, spacing: 6) {
                                    Text(formattedRemainingTime)
                                        .font(.system(size: 32, weight: .black, design: .rounded))
                                        .monospacedDigit()
                                        .contentTransition(.numericText(countsDown: true))
                                        .animation(reduceMotion ? .none : .spring(response: 0.26, dampingFraction: 0.8), value: formattedRemainingTime)
                                        .foregroundColor(primaryText)

                                    Spacer(minLength: 4)

                                    // Clickable Identity Rank + Rest Shield Chips (Cohesive 6pt Squircles)
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Button(action: {
                                            HapticFeedbackService.shared.buttonTap()
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                vm.showIdentityRankChart = true
                                            }
                                        }) {
                                            HStack(spacing: 3) {
                                                Image(systemName: stats.currentIdentityRank.badgeIcon)
                                                    .font(.system(size: 8.5, weight: .bold))
                                                Text(stats.currentIdentityRank.rawValue)
                                                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                                                    .lineLimit(1)
                                                Image(systemName: "chevron.right")
                                                    .font(.system(size: 7, weight: .bold))
                                                    .opacity(0.65)
                                            }
                                            .foregroundColor(PlayfulColor.primary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(
                                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                                    .fill(PlayfulColor.primary.opacity(0.14))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                                    .strokeBorder(PlayfulColor.primary.opacity(0.24), lineWidth: 0.6)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .satisfyingPopOnHover()
                                        .help("Tap to view full Identity Rank chart (\(stats.lifetimeRestActionsCount) rests & habits)")

                                        if stats.restShieldsCount > 0 {
                                            HStack(spacing: 3) {
                                                Image(systemName: "shield.lefthalf.filled")
                                                    .font(.system(size: 8.5, weight: .bold))
                                                    .foregroundColor(PlayfulColor.primary)
                                                Text("\(stats.restShieldsCount) Shield\(stats.restShieldsCount == 1 ? "" : "s")")
                                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                                    .foregroundColor(secondaryText)
                                            }
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(
                                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                                    .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
                                            )
                                            .help("\(stats.restShieldsCount) Rest Shield\(stats.restShieldsCount == 1 ? "" : "s") ready — protects streak if you miss a day")
                                        }

                                        if settings.isCrunchPauseEnabled {
                                            Text("Crunch Pause")
                                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                                .foregroundColor(PlayfulColor.secondary)
                                        }
                                    }
                                }

                                if let quip = vm.petReactionText {
                                    let voiceStyle = CompanionVoiceStyle.forCharacter(settings.activeMascot)
                                    HStack(spacing: 4) {
                                        Image(systemName: "bubble.left.fill")
                                            .font(.system(size: 9, weight: .bold))
                                        Text(quip)
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .lineLimit(2)
                                            .minimumScaleFactor(0.85)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .foregroundColor(PlayfulColor.secondary)
                                    .transition(voiceStyle.bubbleTransition(reduceMotion: reduceMotion))
                                    .animation(voiceStyle.bubbleAnimation(reduceMotion: reduceMotion), value: quip)
                                    .accessibilityLabel("\(settings.activeMascot.name) says: \(quip)")
                                } else if let shieldMsg = stats.lastShieldNotice {
                                    HStack(spacing: 4) {
                                        Image(systemName: "shield.lefthalf.filled")
                                            .font(.system(size: 9.5, weight: .bold))
                                        Text(shieldMsg)
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .foregroundColor(PlayfulColor.primary)
                                } else if timerManager.isGraceWaitingForTyping {
                                    HStack(spacing: 4) {
                                        Image(systemName: "keyboard.badge.ellipsis")
                                            .font(.system(size: 9.5, weight: .bold))
                                        Text("Finishing your thought...")
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(PlayfulColor.secondary)
                                } else if settings.contextualCopyEnabled,
                                          let dailyTip = DialogueEngine.shared.tipOfTheDay(
                                              for: settings.activeMascot,
                                              context: DialogueContext.live(character: settings.activeMascot)
                                          ) {
                                    HStack(spacing: 4) {
                                        Image(systemName: settings.activeMascot.specialty.iconName)
                                            .font(.system(size: 9, weight: .bold))
                                        Text(dailyTip.text)
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .lineLimit(2)
                                            .minimumScaleFactor(0.88)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .foregroundColor(secondaryText)
                                    .accessibilityLabel("Tip of the day from \(settings.activeMascot.name): \(dailyTip.text)")
                                }
                            }
                        }
                        .padding(.horizontal, 2)

                        Spacer(minLength: 6)

                        // 2. Daily Goal & 4-Node Wellness Constellation Strip (Cohesive Theme & Radii)
                        VStack(spacing: 5) {
                            HStack {
                                HStack(spacing: 4) {
                                    Image(systemName: stats.isDailyGoalAchieved ? "checkmark.circle.fill" : "target")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(stats.isDailyGoalAchieved ? PlayfulColor.primary : PlayfulColor.secondary)
                                    Text("Goal: \(stats.todayStats.breaksCompleted)/\(settings.dailyBreakGoal)")
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundColor(primaryText.opacity(0.88))
                                }

                                Spacer()

                                // 4-Node Constellation Chips (Eyes · Water · Posture · Move)
                                HStack(spacing: 4) {
                                    ForEach(WellnessPillar.allCases) { pillar in
                                        let isDone = stats.completedPillarsToday.contains(pillar)
                                        Button(action: {
                                            HapticFeedbackService.shared.buttonTap()
                                            let chimeStep = isDone
                                                ? max(1, stats.completedPillarsToday.count)
                                                : min(WellnessPillar.allCases.count, stats.completedPillarsToday.count + 1)
                                            AudioPlayerService.shared.playTinyWinChime(step: chimeStep)
                                            stats.markPillarCompleted(pillar)
                                        }) {
                                            HStack(spacing: 3) {
                                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                    .fill(isDone ? PlayfulColor.primary : Color.clear)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                            .stroke(isDone ? PlayfulColor.primary : secondaryText.opacity(0.40), lineWidth: 1.1)
                                                    )
                                                    .frame(width: 6, height: 6)

                                                Text(pillar.title)
                                                    .font(.system(size: 8.5, weight: isDone ? .heavy : .semibold, design: .rounded))
                                                    .foregroundColor(isDone ? PlayfulColor.primary : secondaryText.opacity(0.75))
                                            }
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2.5)
                                            .background(
                                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                                    .fill(isDone ? PlayfulColor.primary.opacity(0.14) : Color.clear)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .help(isDone ? "\(pillar.title) logged today" : "Tap to log quick \(pillar.title) win")
                                    }
                                }
                            }

                            GeometryReader { barGeo in
                                let ratio = min(1.0, max(0.0, CGFloat(stats.todayStats.breaksCompleted) / max(1.0, CGFloat(settings.dailyBreakGoal))))
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                                        .frame(height: 4.5)

                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: stats.isDailyGoalAchieved
                                                    ? [PlayfulColor.primary, PlayfulColor.secondary]
                                                    : [PlayfulColor.primary.opacity(0.78), PlayfulColor.primary],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(5, barGeo.size.width * ratio), height: 4.5)
                                        .animation(reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.78), value: ratio)
                                }
                            }
                            .frame(height: 4.5)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                                .strokeBorder(
                                    stats.completedPillarsToday.count >= WellnessPillar.allCases.count
                                        ? AnyShapeStyle(LinearGradient(colors: [PlayfulColor.primary.opacity(0.55), PlayfulColor.secondary.opacity(0.45)], startPoint: .leading, endPoint: .trailing))
                                        : AnyShapeStyle(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07)),
                                    lineWidth: stats.completedPillarsToday.count >= WellnessPillar.allCases.count ? 1.0 : 0.5
                                )
                        )
                        .shadow(color: stats.completedPillarsToday.count >= WellnessPillar.allCases.count ? PlayfulColor.primary.opacity(0.18) : .clear, radius: 6)

                        Spacer(minLength: 6)

                        // 3. Action Row: Hero Capsule Primary CTA + Consistent 11pt Squircle Secondary
                        HStack(spacing: 10) {
                            Button(action: {
                                timerManager.triggerBreak(type: timerManager.nextBreakType)
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: "cup.and.saucer.fill")
                                        .font(.system(size: 11, weight: .bold))
                                    Text("Take Break Now")
                                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.5, horizontalPadding: 8, verticalPadding: 9.5)

                            Button(action: {
                                timerManager.snoozeBreak(seconds: 300)
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: "moon.zzz.fill")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(stats.remainingSnoozesToday > 0 ? "Snooze 5m" : "No Snoozes Left")
                                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .pressable3D(variant: .secondary, cornerRadius: PlayfulRadius.medium, depth: 3.5, horizontalPadding: 8, verticalPadding: 9.5)
                            .disabled(stats.remainingSnoozesToday <= 0)
                            .opacity(stats.remainingSnoozesToday > 0 ? 1.0 : 0.45)
                        }

                        Spacer(minLength: 8)

                        // 4. Quick Usability Shelf: 3 Mini Metric Squircles (8pt Radius, Cohesive Theme)
                        HStack(spacing: 8) {
                            HStack(spacing: 4) {
                                Image(systemName: "hourglass")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(PlayfulColor.primary)
                                Text(stats.todayStats.formattedWorkTime)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(primaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
                            )

                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(stats.currentStreakDays > 0 ? PlayfulColor.secondary : secondaryText.opacity(0.7))
                                Text(stats.currentStreakDays > 0 ? "\(stats.currentStreakDays)d Streak" : "Start Streak")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(primaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
                            )

                            HStack(spacing: 4) {
                                Image(systemName: "bell.badge")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(PlayfulColor.primary)
                                Text("\(stats.remainingSnoozesToday) snoozes")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(primaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
                            )
                        }

                        Spacer(minLength: 8)

                        // 5. Secondary Quick Links: Skip & Stop
                        HStack(spacing: 14) {
                            Button(action: {
                                timerManager.advanceSkipUpcomingBreak()
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "forward.fill")
                                        .font(.system(size: 8.5))
                                    Text("Skip upcoming (-4 pts)")
                                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                }
                                .foregroundColor(mutedText)
                            }
                            .buttonStyle(.plain)

                            Text("•")
                                .font(.system(size: 8))
                                .foregroundColor(mutedText.opacity(0.4))

                            Button(action: {
                                HapticFeedbackService.shared.buttonTap()
                                timerManager.stopWorkMode()
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "stop.fill")
                                        .font(.system(size: 8.5))
                                    Text("Stop Iris")
                                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                }
                                .foregroundColor(mutedText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    // Running Active State (Classic)
                    VStack(spacing: 0) {
                        VStack(spacing: 3) {
                            Text(formattedRemainingTime)
                                .font(.system(size: 34, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText(countsDown: true))
                                .animation(reduceMotion ? .none : .spring(response: 0.26, dampingFraction: 0.8), value: formattedRemainingTime)
                                .foregroundColor(primaryText)
                        }

                        Spacer(minLength: 8)

                        HStack(spacing: 10) {
                            Button(action: {
                                timerManager.triggerBreak(type: timerManager.nextBreakType)
                            }) {
                                Text("Take Break Now")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(primaryButtonFg)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(primaryButtonBg))
                            }
                            .buttonStyle(.plain)
                            .satisfyingPopOnHover()

                            Button(action: {
                                timerManager.snoozeBreak(seconds: 300)
                            }) {
                                Text(stats.remainingSnoozesToday > 0 ? "Snooze 5m" : "No Snoozes")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(primaryText)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                                            .fill(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: PlayfulRadius.medium, style: .continuous)
                                            .strokeBorder(isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.12), lineWidth: 0.5)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(stats.remainingSnoozesToday <= 0)
                            .opacity(stats.remainingSnoozesToday > 0 ? 1.0 : 0.45)
                            .satisfyingPopOnHover()
                        }

                        Spacer(minLength: 8)

                        // Classic Quick Stats
                        HStack(spacing: 8) {
                            HStack(spacing: 4) {
                                Image(systemName: "hourglass")
                                    .font(.system(size: 9))
                                Text(stats.todayStats.formattedWorkTime)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                            }
                            .foregroundColor(secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            )

                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 9))
                                Text("\(stats.todayStats.breaksCompleted) breaks")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                            }
                            .foregroundColor(secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            )
                        }

                        Spacer(minLength: 8)

                        // Advance Skip button: Skip upcoming break (-4 pts penalty)
                        Button(action: {
                            timerManager.advanceSkipUpcomingBreak()
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "forward.fill")
                                    .font(.system(size: 9))
                                Text("Skip upcoming break (-4 pts)")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                            }
                            .foregroundColor(secondaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                                    .strokeBorder(isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08), lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(.plain)
                        .satisfyingPopOnHover()

                        Spacer(minLength: 8)

                        Button(action: {
                            HapticFeedbackService.shared.buttonTap()
                            timerManager.stopWorkMode()
                        }) {
                            Text("Stop Iris")
                                .font(.system(size: 11, weight: .regular, design: .rounded))
                                .foregroundColor(mutedText)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func featureBadge(icon: String, text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 8.5))
                .foregroundColor(PlayfulColor.mintGreen)
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(secondaryText.opacity(0.85))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
        )
    }

    // MARK: - Stats Tab (Screenshots 2 & 4)
    private var statsTabView: some View {
        ZStack(alignment: .top) {
            if vm.showScreenScoreExplainer {
                screenScoreExplainerView
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
            } else if vm.showMonthCalendarView {
                monthCalendarView
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.92, anchor: .topLeading)).combined(with: .offset(y: -6)),
                                removal: .opacity.combined(with: .scale(scale: 0.95, anchor: .topLeading))
                            )
                    )
            } else {
                normalStatsView
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.80), value: vm.showMonthCalendarView)
        .animation(reduceMotion ? .none : .spring(response: 0.30, dampingFraction: 0.82), value: vm.showScreenScoreExplainer)
    }

    // MARK: - Monthly Calendar Insights View (Inline 384x296)
    private var monthCalendarView: some View {
        let report = stats.monthlyReport(for: vm.selectedCalendarMonthDate)
        let cal = POSIXDateFormatters.gregorianCalendar
        let firstDate = cal.date(from: DateComponents(year: report.year, month: report.month, day: 1)) ?? Date()
        let firstWeekday = cal.component(.weekday, from: firstDate) // 1 = Sun
        let leadingSpaces = max(0, firstWeekday - 1)
        let totalCells = leadingSpaces + report.daysInMonth
        let weekRows = Int(ceil(Double(totalCells) / 7.0))
        let cellHeight: CGFloat = weekRows >= 6 ? 19.0 : 22.0
        let gridSpacing: CGFloat = weekRows >= 6 ? 2.5 : 3.5

        let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return VStack(spacing: 5) {
            // 1. Month Switcher + Today Shortcut + Close
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Button(action: {
                        HapticFeedbackService.shared.dateStep()
                        withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.16)) {
                            vm.stepCalendarMonth(-1)
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(secondaryText)
                            .frame(width: 24, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Previous Month")

                    Text(report.monthTitle)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)

                    Button(action: {
                        if vm.canStepCalendarMonthForward {
                            HapticFeedbackService.shared.dateStep()
                            withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.16)) {
                                vm.stepCalendarMonth(1)
                            }
                        }
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(vm.canStepCalendarMonthForward ? secondaryText : secondaryText.opacity(0.25))
                            .frame(width: 24, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(vm.canStepCalendarMonthForward)
                    .help("Next Month")
                }

                Spacer()

                if vm.canStepCalendarMonthForward || vm.selectedDateOffset != 0 {
                    Button(action: {
                        HapticFeedbackService.shared.dateStep()
                        withAnimation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.80)) {
                            vm.selectedCalendarMonthDate = Date()
                            vm.selectedDateOffset = 0
                            vm.showMonthCalendarView = false
                        }
                    }) {
                        Text("Today")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(PlayfulColor.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                    .fill(PlayfulColor.primary.opacity(0.14))
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Jump to Today's Score")
                }

                Button(action: {
                    withAnimation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.80)) {
                        vm.showMonthCalendarView = false
                    }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13.5))
                        .foregroundColor(secondaryText)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Back to Daily Stats")
            }

            // 2. Monthly Insights Summary Strip
            HStack(spacing: 5) {
                monthInsightChip(
                    value: report.averageEyeScore > 0 ? "\(report.averageEyeScore)%" : "--",
                    label: "Avg Score",
                    icon: "sparkles",
                    tint: report.averageEyeScore > 0 ? report.overallIndexLevel.accentColor : secondaryText
                )
                monthInsightChip(
                    value: report.formattedTotalWorkTime,
                    label: "\(report.activeDaysCount)d Active",
                    icon: "hourglass",
                    tint: PlayfulColor.primary
                )
                monthInsightChip(
                    value: "\(report.totalBreaksCompleted)",
                    label: "Rests",
                    icon: "cup.and.saucer.fill",
                    tint: PlayfulColor.secondary
                )
                monthInsightChip(
                    value: "\(report.totalWellnessCompleted)",
                    label: "Habits",
                    icon: "leaf.fill",
                    tint: PlayfulColor.primary
                )
            }

            // 3. Weekday Header Row
            HStack(spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, sym in
                    Text(sym)
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundColor(mutedText)
                        .frame(maxWidth: .infinity)
                }
            }

            // 4. Monthly Heatmap Grid (Tap any past/today day to view daily stats)
            LazyVGrid(columns: columns, spacing: gridSpacing) {
                ForEach(0..<leadingSpaces, id: \.self) { _ in
                    Color.clear
                        .frame(height: cellHeight)
                }

                ForEach(1...report.daysInMonth, id: \.self) { day in
                    let dayOffset = PopoverViewModel.dayOffsetFromToday(year: report.year, month: report.month, day: day)
                    let isToday = (dayOffset == 0)
                    let isSelected = (dayOffset == vm.selectedDateOffset)
                    let isFuture = (dayOffset ?? 1) > 0
                    let dayStat: DailyStats = (day - 1 < report.dailyStats.count)
                        ? report.dailyStats[day - 1]
                        : DailyStats(dateString: String(format: "%04d-%02d-%02d", report.year, report.month, day))
                    let isActive = !isFuture && (dayStat.workTimeSeconds > 0 || dayStat.totalBreaksScheduled > 0)

                    Button(action: {
                        guard let offset = dayOffset, offset <= 0 else { return }
                        HapticFeedbackService.shared.dateStep()
                        withAnimation(reduceMotion ? .none : .spring(response: 0.34, dampingFraction: 0.80)) {
                            vm.selectedDateOffset = offset
                            vm.showMonthCalendarView = false
                        }
                    }) {
                        HStack(spacing: 2) {
                            Text("\(day)")
                                .font(.system(size: 9.5, weight: (isToday || isSelected) ? .heavy : (isActive ? .bold : .medium), design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(
                                    isFuture
                                        ? mutedText.opacity(0.45)
                                        : (isToday ? PlayfulColor.primary : (isActive ? primaryText : secondaryText.opacity(0.72)))
                                )

                            if dayStat.hasEnoughScreenTime && !isFuture {
                                Circle()
                                    .fill(dayStat.indexLevel.accentColor)
                                    .frame(width: 4, height: 4)
                            } else if isActive {
                                Circle()
                                    .fill(PlayfulColor.primary.opacity(0.55))
                                    .frame(width: 3.5, height: 3.5)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: cellHeight)
                        .background(
                            RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                .fill(
                                    dayStat.hasEnoughScreenTime && !isFuture
                                        ? dayStat.indexLevel.accentColor.opacity(isDark ? 0.20 : 0.15)
                                        : (isActive
                                            ? PlayfulColor.primary.opacity(isDark ? 0.12 : 0.09)
                                            : (isDark ? Color.white.opacity(0.035) : Color.black.opacity(0.025)))
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                                .strokeBorder(
                                    isToday
                                        ? PlayfulColor.primary.opacity(0.85)
                                        : (isSelected ? (isDark ? Color.white.opacity(0.45) : Color.black.opacity(0.35)) : Color.clear),
                                    lineWidth: (isToday || isSelected) ? 1.0 : 0.0
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isFuture)
                    .help(
                        isFuture
                            ? "Upcoming day"
                            : (dayStat.hasEnoughScreenTime
                                ? "\(dayStat.dateString): \(dayStat.eyeScore)% \(dayStat.indexLevel.title) · \(dayStat.breaksCompleted) rests · \(dayStat.formattedWorkTime)"
                                : (isActive ? "\(dayStat.dateString): \(dayStat.breaksCompleted) rests · \(dayStat.formattedWorkTime)" : "\(dayStat.dateString): No activity recorded"))
                    )
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.055) : Color.black.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
        )
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func monthInsightChip(value: String, label: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(tint)
                Text(value)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Text(label)
                .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                .foregroundColor(secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3.5)
        .padding(.horizontal, 3)
        .background(
            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.055) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                .strokeBorder(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private var normalStatsView: some View {
        let currentDisplayStats = stats.stats(for: vm.selectedDateOffset)

        return VStack(spacing: 4) {
            // Date Switcher: < Today's Screen Score > (Generous 26x22 hit targets for reliable switching)
            HStack(spacing: 4) {
                Button(action: {
                    HapticFeedbackService.shared.dateStep()
                    withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.15)) {
                        vm.stepDayBackward()
                    }
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(secondaryText.opacity(0.85))
                        .frame(width: 26, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Previous Day")

                Text(vm.dateTitle(for: vm.selectedDateOffset))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(primaryText.opacity(0.9))
                    .frame(minWidth: 140)
                    .multilineTextAlignment(.center)

                Button(action: {
                    guard vm.canStepDayForward else { return }
                    HapticFeedbackService.shared.dateStep()
                    withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.15)) {
                        vm.stepDayForward()
                    }
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(vm.canStepDayForward ? secondaryText.opacity(0.85) : secondaryText.opacity(0.22))
                        .frame(width: 26, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .allowsHitTesting(vm.canStepDayForward)
                .help("Next Day")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08), lineWidth: 0.5)
            )
            .zIndex(2)

            // Iris Multi-Arc Rainbow Gauge Flanked with Space Layout Widgets
            gaugeSectionWithFlanks(currentDisplayStats: currentDisplayStats)
                .padding(.top, 2)

            // Speech Bubble Notch Pill / Health Index Badge (Single score inside gauge; clean space above Optimal)
            Group {
                if !currentDisplayStats.hasEnoughScreenTime {
                    HStack(spacing: 5) {
                        Text(vm.selectedDateOffset < 0 ? "No screen time recorded for this day" : "Not enough screen time to calculate the score")
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundColor(secondaryText)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 3.5)
                    .background(
                        SpeechBubbleNotchShape()
                            .fill(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                    )
                    .overlay(
                        SpeechBubbleNotchShape()
                            .stroke(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.10), lineWidth: 0.5)
                    )
                } else {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(currentDisplayStats.indexLevel.accentColor)
                            .frame(width: 7, height: 7)
                        Text(currentDisplayStats.indexLevel.title)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundColor(currentDisplayStats.indexLevel.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 3.5)
                    .background(
                        RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                            .fill(currentDisplayStats.indexLevel.accentColor.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                            .strokeBorder(currentDisplayStats.indexLevel.accentColor.opacity(0.35), lineWidth: 0.8)
                    )
                }
            }
            .padding(.top, 4)

            // What is screen score button
            Button(action: {
                withAnimation(reduceMotion ? .none : .spring(response: 0.30, dampingFraction: 0.82)) {
                    vm.showScreenScoreExplainer = true
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 9.5))
                    Text("What is screen score?")
                        .font(.system(size: 10, weight: .regular, design: .rounded))
                }
                .foregroundColor(mutedText)
            }
            .buttonStyle(.plain)

            if settings.uiStyle == .playful && currentDisplayStats.hasEnoughScreenTime {
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(stats.currentStreakDays > 0 ? PlayfulColor.secondary : secondaryText.opacity(0.7))
                        Text(stats.currentStreakDays > 0 ? "\(stats.currentStreakDays)-Day Streak" : "Start Streak")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                    }

                    Text("•")
                        .foregroundColor(secondaryText.opacity(0.4))

                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(PlayfulColor.primary)
                        Text("\(currentDisplayStats.breaksCompleted) of \(settings.dailyBreakGoal) breaks")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
                )
            }

            if vm.selectedDateOffset == 0 && !timerManager.isWorkModeActive {
                // Today's stats are frozen card
                VStack(spacing: 6) {
                    Image(systemName: "snowflake")
                        .font(.system(size: 22, weight: .light))
                        .foregroundColor(iconTint)
                        .padding(.top, 4)

                    Text("Today's stats are frozen")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(primaryText)

                    Text("Iris is currently stopped, so no activity is being\ntracked. Start Iris to resume recording.")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(secondaryText)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 22)

                    if settings.uiStyle == .playful {
                        Button(action: {
                            timerManager.startWorkMode()
                            vm.selectedTab = "Now"
                        }) {
                            Text("Start Iris")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .pressable3D(variant: .primary, cornerRadius: PlayfulRadius.pill, depth: 3.0, horizontalPadding: 22, verticalPadding: 6.5)
                        .padding(.top, 2)
                    } else {
                        Button(action: {
                            timerManager.startWorkMode()
                            vm.selectedTab = "Now"
                        }) {
                            Text("Start Iris")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(primaryButtonFg)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 6.5)
                                .background(
                                    Capsule()
                                        .fill(primaryButtonBg)
                                )
                        }
                        .buttonStyle(.plain)
                        .satisfyingPopOnHover()
                        .padding(.top, 2)
                    }
                }
            } else {
                // Active Stats Display: 4-Column Activity Grid with real points
                HStack(spacing: 6) {
                    statColumn(label: "Taken", value: "\(currentDisplayStats.breaksCompleted)", subtext: "+3 pts", icon: "checkmark.circle.fill", accent: PlayfulColor.primary)
                    statColumn(label: "Snoozed", value: "\(currentDisplayStats.breaksSnoozed)", subtext: currentDisplayStats.breaksSnoozed > 1 ? "-2 pts" : "0 pts", icon: "moon.zzz.fill", accent: PlayfulColor.secondary)
                    statColumn(
                        label: "Skipped",
                        value: "\(currentDisplayStats.breaksSkipped + currentDisplayStats.advanceSkips)",
                        subtext: currentDisplayStats.advanceSkips > 0 ? "-4 pts" : "-5 pts",
                        icon: "forward.fill",
                        accent: PlayfulColor.coral
                    )
                    statColumn(label: "Screen Time", value: currentDisplayStats.formattedWorkTime, subtext: "", icon: "hourglass", accent: PlayfulColor.primary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func statColumn(label: String, value: String, subtext: String, icon: String, accent: Color) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(accent)
                Text(label)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(secondaryText)
            }

            Text(value)
                .font(.system(size: 14.5, weight: .black, design: .rounded))
                .foregroundColor(primaryText)

            if !subtext.isEmpty {
                Text(subtext)
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                    .foregroundColor(subtext.contains("+") ? PlayfulColor.primary : (subtext.contains("-") ? PlayfulColor.coral : secondaryText.opacity(0.6)))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous)
                            .fill(subtext.contains("+") ? PlayfulColor.primary.opacity(0.14) : (subtext.contains("-") ? PlayfulColor.coral.opacity(0.14) : Color.clear))
                    )
            } else {
                Text("focus")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundColor(PlayfulColor.primary.opacity(0.85))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4.5)
        .padding(.horizontal, 2)
        .background(
            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.5)
        )
    }

    // MARK: - Flanked Rainbow Gauge Section
    @ViewBuilder
    private func gaugeSectionWithFlanks(currentDisplayStats: DailyStats) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            // Left Flank (Aligned flush with left card edge, resting smoothly along lower gauge baseline)
            if settings.statsFlankStyle != .minimal {
                leftFlankView(currentDisplayStats: currentDisplayStats)
                    .frame(width: 96, height: 64, alignment: .bottomLeading)
            } else {
                Spacer().frame(width: 96, height: 64)
            }

            Spacer(minLength: 4)

            // Centered Circular Rainbow Gauge
            AnimatedRainbowGaugeView(
                currentDisplayStats: currentDisplayStats,
                isDark: isDark,
                primaryText: primaryText,
                openCount: vm.openCount,
                dateOffset: vm.selectedDateOffset
            )

            Spacer(minLength: 4)

            // Right Flank (Aligned flush with right card edge, resting symmetrically along lower gauge baseline)
            if settings.statsFlankStyle != .minimal {
                rightFlankView(currentDisplayStats: currentDisplayStats)
                    .frame(width: 96, height: 64, alignment: .bottomTrailing)
            } else {
                Spacer().frame(width: 96, height: 64)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func leftFlankView(currentDisplayStats: DailyStats) -> some View {
        switch settings.statsFlankStyle {
        case .breakdown:
            // 1. Ring Breakdown: Compliance Ring
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .stroke(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 3.5)
                        .frame(width: 30, height: 30)
                    Circle()
                        .trim(from: 0, to: CGFloat(currentDisplayStats.breakComplianceRatio))
                        .stroke(
                            LinearGradient(colors: [PlayfulColor.sunflower, Color.orange], startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                        )
                        .frame(width: 30, height: 30)
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(currentDisplayStats.breakComplianceRatio * 100))%")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Compliance")
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(primaryText.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(currentDisplayStats.breaksCompleted)/\(max(1, currentDisplayStats.totalBreaksScheduled)) taken")
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .padding(.bottom, 2)

        case .companion:
            // 2. Active Mascot Reaction
            HStack(spacing: 5) {
                let mood: MascotMood = {
                    if currentDisplayStats.eyeScore >= 90 { return .celebrating }
                    if currentDisplayStats.eyeScore >= 75 { return .idle }
                    if currentDisplayStats.eyeScore >= 60 { return .encouraging }
                    return .sleepy
                }()
                IrisMascotView(size: 36, mood: mood, character: settings.activeMascot)

                VStack(alignment: .leading, spacing: 1) {
                    Text(settings.activeMascot.name)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                    Text(currentDisplayStats.indexLevel.title)
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundColor(currentDisplayStats.indexLevel.accentColor)
                        .lineLimit(1)
                }
            }
            .padding(.bottom, 2)

        case .sparkline:
            // 3. 7-Day Trend Sparkline (Lowered & symmetrically framed to match Week Avg)
            VStack(alignment: .leading, spacing: 3) {
                Text("7-Day Trend")
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundColor(secondaryText.opacity(0.85))
                    .lineLimit(1)

                HStack(alignment: .bottom, spacing: 3.5) {
                    ForEach(-6...0, id: \.self) { offset in
                        let dayStat = stats.stats(for: offset)
                        let score = dayStat.hasEnoughScreenTime ? dayStat.eyeScore : 0
                        let barHeight = max(3.5, CGFloat(score) / 100.0 * 16.0)
                        let isToday = (offset == 0)

                        VStack(spacing: 1.5) {
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(isToday ? currentDisplayStats.indexLevel.accentColor : (isDark ? Color.white.opacity(score > 0 ? 0.35 : 0.14) : Color.black.opacity(score > 0 ? 0.35 : 0.14)))
                                .frame(width: 5, height: barHeight)

                            Text(dayLetter(for: offset))
                                .font(.system(size: 6.5, weight: isToday ? .bold : .regular, design: .rounded))
                                .foregroundColor(isToday ? primaryText : secondaryText.opacity(0.62))
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(width: 92, height: 48, alignment: .center)
            .background(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.5)
            )

        case .legend:
            // 4. Activity Ring Legend (Left: Score & Taken)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4.5) {
                    Circle().fill(PlayfulColor.grape).frame(width: 6, height: 6)
                    Text("Score")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                    Spacer()
                    Text("\(currentDisplayStats.eyeScore)%")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                }
                HStack(spacing: 4.5) {
                    Circle().fill(PlayfulColor.secondary).frame(width: 6, height: 6)
                    Text("Taken")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                    Spacer()
                    Text("\(currentDisplayStats.breaksCompleted)")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                }
            }
            .padding(.bottom, 4)

        case .minimal:
            EmptyView()
        }
    }

    @ViewBuilder
    private func rightFlankView(currentDisplayStats: DailyStats) -> some View {
        switch settings.statsFlankStyle {
        case .breakdown:
            // 1. Ring Breakdown: Wellness Habits Ring
            HStack(spacing: 6) {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Micro-Habits")
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(primaryText.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(min(8, currentDisplayStats.wellnessCompleted))/8 daily")
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText.opacity(0.8))
                        .lineLimit(1)
                }

                ZStack {
                    Circle()
                        .stroke(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 3.5)
                        .frame(width: 30, height: 30)
                    Circle()
                        .trim(from: 0, to: CGFloat(currentDisplayStats.wellnessRatio))
                        .stroke(
                            LinearGradient(
                                colors: [Color(red: 0.10, green: 0.85, blue: 0.80), Color(red: 0.20, green: 0.95, blue: 0.65)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                        )
                        .frame(width: 30, height: 30)
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Color(red: 0.10, green: 0.85, blue: 0.80))
                }
            }
            .padding(.bottom, 2)

        case .companion:
            // 2. Active Mascot Reaction: Live Next Rest / Rest Action
            VStack(alignment: .trailing, spacing: 3) {
                if timerManager.isWorkModeActive {
                    HStack(spacing: 3) {
                        Image(systemName: "timer")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(PlayfulColor.mintGreen)
                        Text(formattedRemainingTime)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText)
                    }
                    Button(action: {
                        HapticFeedbackService.shared.buttonTap()
                        timerManager.triggerBreak(type: timerManager.nextBreakType)
                    }) {
                        Text("REST NOW")
                            .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.teal))
                    }
                    .buttonStyle(.plain)
                    .satisfyingPopOnHover()
                } else {
                    Button(action: {
                        HapticFeedbackService.shared.buttonTap()
                        timerManager.startWorkMode()
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8, weight: .black))
                            Text("START")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 2)

        case .sparkline:
            // 3. 7-Day Sparkline: Summary (Matched 92x48 bottom card mirroring 7-Day Trend)
            VStack(alignment: .trailing, spacing: 1.5) {
                Text("Week Avg")
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundColor(secondaryText.opacity(0.85))
                    .lineLimit(1)

                let scores = (-6...0).compactMap { offset -> Int? in
                    let st = stats.stats(for: offset)
                    return st.hasEnoughScreenTime ? st.eyeScore : nil
                }
                let avg = scores.isEmpty ? 0 : (scores.reduce(0, +) / scores.count)
                let best = scores.max() ?? 0

                Text("\(avg)%")
                    .font(.system(size: 13.5, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(primaryText)

                HStack(spacing: 2.5) {
                    Text("Best:")
                        .font(.system(size: 7.5, weight: .medium, design: .rounded))
                        .foregroundColor(mutedText)
                    Text("\(best)%")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(PlayfulColor.primary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(width: 92, height: 48, alignment: .trailing)
            .background(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.5)
            )

        case .legend:
            // 4. Activity Ring Legend (Right: Habits & Overtime)
            VStack(alignment: .trailing, spacing: 6) {
                HStack(spacing: 4.5) {
                    Text("\(min(8, currentDisplayStats.wellnessCompleted))/8")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                    Spacer()
                    Text("Habits")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                    Circle().fill(Color(red: 0.10, green: 0.85, blue: 0.80)).frame(width: 6, height: 6)
                }
                HStack(spacing: 4.5) {
                    Text("\(currentDisplayStats.overtimeIntervalsCount)×")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                    Spacer()
                    Text("Overtime")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                    Circle().fill(Color(red: 0.95, green: 0.40, blue: 0.35)).frame(width: 6, height: 6)
                }
            }
            .padding(.trailing, 2)
            .padding(.bottom, 12)

        case .minimal:
            EmptyView()
        }
    }

    private func dayLetter(for offset: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEEE"
        return formatter.string(from: date)
    }

    // MARK: - Screen Score Explainer Card
    private var screenScoreExplainerView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(Color(red: 0.10, green: 0.85, blue: 0.80))
                    Text("How Screen Score Works")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(primaryText)
                }

                Spacer()

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        vm.showScreenScoreExplainer = false
                    }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(secondaryText)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 2)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Benchmark: Starts at 100 points each day.")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Deductions & Penalties:")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(Color.orange)
                        Text("• Break Skipped: -5 pts during break prompt")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                        Text("• Advance Skip: -4 pts before break starts")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                        Text("• Repeated Snooze: -2 pts after 1st free snooze")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                        Text("• Continuous Strain: -2 pts per 15m overtime")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Recovery Credits:")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(Color.teal)
                        Text("• Break Completed: +3 pts recovery credit")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                        Text("• Wellness Habit: +1 pt per micro-habit (up to 8/day)")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(secondaryText)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("3 Rainbow Gauge Rings:")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText)
                        HStack(spacing: 5) {
                            Circle().fill(PlayfulColor.grape).frame(width: 6, height: 6)
                            Text("Outer Violet: Overall Screen Score (%)")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(secondaryText)
                        }
                        HStack(spacing: 5) {
                            Circle().fill(PlayfulColor.secondary).frame(width: 6, height: 6)
                            Text("Middle Amber: Break Compliance (taken / scheduled)")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(secondaryText)
                        }
                        HStack(spacing: 5) {
                            Circle().fill(PlayfulColor.primary).frame(width: 6, height: 6)
                            Text("Inner Teal: Micro-Habits (0–8 daily goal)")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(secondaryText)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Index Scale:")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText)
                        Text("● 90–100%: Optimal  ● 75–89%: Balanced\n● 60–74%: Moderate  ● 0–59%: High Strain")
                            .font(.system(size: 9.5, design: .rounded))
                            .foregroundColor(mutedText)
                    }
                }
                .padding(.vertical, 2)
            }

            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    vm.showScreenScoreExplainer = false
                }
            }) {
                Text("Back to Stats")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(primaryButtonFg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(primaryButtonBg))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Gear Context Menu (Screenshot 3)
    private func openGearMenu() {
        let menu = NSMenu()

        // 1. Start / Stop Iris (⇧⌘R)
        let toggleTitle = timerManager.isWorkModeActive ? "Stop Iris" : "Start Iris"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(MenuBarManager.shared.toggleWorkModeFromMenu), keyEquivalent: "R")
        toggleItem.keyEquivalentModifierMask = [.command, .shift]
        toggleItem.target = MenuBarManager.shared
        menu.addItem(toggleItem)

        menu.addItem(NSMenuItem.separator())

        let resetDayItem = NSMenuItem(title: "Reset Today's Score", action: #selector(MenuBarManager.shared.resetTodayStatsFromMenu), keyEquivalent: "")
        resetDayItem.target = MenuBarManager.shared
        menu.addItem(resetDayItem)

        let resetAllItem = NSMenuItem(title: "Reset All Scores & Stats...", action: #selector(MenuBarManager.shared.resetAllStatsFromMenu), keyEquivalent: "")
        resetAllItem.target = MenuBarManager.shared
        menu.addItem(resetAllItem)

        menu.addItem(NSMenuItem.separator())

        // Start at Login toggle item
        let startAtLoginItem = NSMenuItem(title: "Start at Login", action: #selector(MenuBarManager.shared.toggleStartAtLogin), keyEquivalent: "")
        startAtLoginItem.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
        startAtLoginItem.target = MenuBarManager.shared
        menu.addItem(startAtLoginItem)

        // Show Timer in Menu Bar toggle item
        let showTimerItem = NSMenuItem(title: "Show Timer in Menu Bar", action: #selector(MenuBarManager.shared.toggleMenuBarTimerFromMenu), keyEquivalent: "")
        showTimerItem.state = AppSettings.shared.showMenuBarTimer ? .on : .off
        showTimerItem.target = MenuBarManager.shared
        menu.addItem(showTimerItem)

        // Notch Whisper toggle item
        let notchWhisperItem = NSMenuItem(title: "Notch Whisper", action: #selector(MenuBarManager.shared.toggleNotchWhisperFromMenu), keyEquivalent: "")
        notchWhisperItem.state = AppSettings.shared.notchWhisperEnabled ? .on : .off
        notchWhisperItem.target = MenuBarManager.shared
        menu.addItem(notchWhisperItem)

        // Crunch / Weekend Pause toggle item (Protects Streak)
        let crunchPauseItem = NSMenuItem(title: "Crunch Pause (Protect Streak)", action: #selector(MenuBarManager.shared.toggleCrunchPauseFromMenu), keyEquivalent: "")
        crunchPauseItem.state = AppSettings.shared.isCrunchPauseEnabled ? .on : .off
        crunchPauseItem.target = MenuBarManager.shared
        menu.addItem(crunchPauseItem)

        menu.addItem(NSMenuItem.separator())

        // 2. Links
        let roadmapItem = NSMenuItem(title: "Roadmap and Feedback", action: #selector(MenuBarManager.shared.openRoadmap), keyEquivalent: "")
        roadmapItem.target = MenuBarManager.shared
        menu.addItem(roadmapItem)

        let docsItem = NSMenuItem(title: "Documentation", action: #selector(MenuBarManager.shared.openDocs), keyEquivalent: "")
        docsItem.target = MenuBarManager.shared
        menu.addItem(docsItem)

        let discordItem = NSMenuItem(title: "Join Discord", action: #selector(MenuBarManager.shared.openDiscord), keyEquivalent: "")
        discordItem.target = MenuBarManager.shared
        menu.addItem(discordItem)

        let coffeeItem = NSMenuItem(title: "Buy Me a Coffee ☕", action: #selector(MenuBarManager.shared.openBuyMeACoffee), keyEquivalent: "")
        if let cupImage = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Buy Me a Coffee") {
            let tinted = cupImage.withSymbolConfiguration(.init(paletteColors: [NSColor(red: 1.0, green: 0.78, blue: 0.12, alpha: 1.0)]))
            coffeeItem.image = tinted ?? cupImage
        }
        coffeeItem.target = MenuBarManager.shared
        menu.addItem(coffeeItem)

        menu.addItem(NSMenuItem.separator())

        // 3. Pro / License status
        let licenseItem = NSMenuItem(title: "Iris", action: nil, keyEquivalent: "")
        licenseItem.isEnabled = false
        menu.addItem(licenseItem)

        menu.addItem(NSMenuItem.separator())

        // 4. Version info
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.1.1"
        let versionItem = NSMenuItem(title: "Version \(appVersion)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        let aboutItem = NSMenuItem(title: "About...", action: #selector(MenuBarManager.shared.openAbout), keyEquivalent: "")
        aboutItem.target = MenuBarManager.shared
        menu.addItem(aboutItem)

        let updateItem = NSMenuItem(title: "Check for updates...", action: #selector(MenuBarManager.shared.checkForUpdates), keyEquivalent: "")
        updateItem.target = MenuBarManager.shared
        menu.addItem(updateItem)

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(MenuBarManager.shared.openSettings), keyEquivalent: ",")
        settingsItem.target = MenuBarManager.shared
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        // 5. Quit
        let quitItem = NSMenuItem(title: "Quit", action: #selector(MenuBarManager.shared.quitApp), keyEquivalent: "q")
        quitItem.target = MenuBarManager.shared
        menu.addItem(quitItem)

        // Position menu directly below the main popover window to prevent overlapping
        if let panel = MenuBarManager.shared.statusPanel {
            let menuX = panel.frame.maxX - 220
            let menuY = panel.frame.minY - 4
            menu.popUp(positioning: nil, at: NSPoint(x: menuX, y: menuY), in: nil)
        } else if let window = NSApp.keyWindow {
            let menuX = window.frame.maxX - 220
            let menuY = window.frame.minY - 4
            menu.popUp(positioning: nil, at: NSPoint(x: menuX, y: menuY), in: nil)
        } else {
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
    }
}
