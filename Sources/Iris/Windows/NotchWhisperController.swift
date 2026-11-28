import AppKit
import SwiftUI
import Combine

// MARK: - Non-Activating Notch Whisper Window
final class NotchWhisperPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Dynamic Island / Hardware Notch Lip Silhouette (macOS 13+)
struct NotchLipShape: Shape {
    var topEarRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topEarRadius, bottomCornerRadius) }
        set {
            topEarRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let w = max(rect.width, 40)
        let h = max(rect.height, 24)
        let ear = min(topEarRadius, w * 0.14, h * 0.4)
        let corner = min(bottomCornerRadius, (w - ear * 2) * 0.45, max(4, h - ear))

        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))

        // Top-right concave flare down into body
        path.addQuadCurve(
            to: CGPoint(x: w - ear, y: ear),
            control: CGPoint(x: w - ear, y: 0)
        )

        // Right vertical rim down to bottom corner
        path.addLine(to: CGPoint(x: w - ear, y: h - corner))

        // Bottom-right convex corner
        path.addQuadCurve(
            to: CGPoint(x: w - ear - corner, y: h),
            control: CGPoint(x: w - ear, y: h)
        )

        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: ear + corner, y: h))

        // Bottom-left convex corner
        path.addQuadCurve(
            to: CGPoint(x: ear, y: h - corner),
            control: CGPoint(x: ear, y: h)
        )

        // Left vertical rim up to ear flare
        path.addLine(to: CGPoint(x: ear, y: ear))

        // Top-left concave flare back to bezel
        path.addQuadCurve(
            to: CGPoint(x: 0, y: 0),
            control: CGPoint(x: ear, y: 0)
        )

        path.closeSubpath()
        return path
    }
}

// MARK: - Notch Whisper Controller
public final class NotchWhisperController: ObservableObject {
    public static let shared = NotchWhisperController()

    public enum WhisperMode: Equatable {
        case countdown
        case courtesyResume
        case idleReturned(idleMinutes: Int)
        case preview
    }

    @Published public private(set) var isVisible: Bool = false
    @Published public private(set) var isPreviewing: Bool = false
    @Published public private(set) var isExpanded: Bool = false
    @Published public private(set) var whisperMode: WhisperMode = .countdown
    @Published public private(set) var secondsRemaining: Int = 15
    @Published public private(set) var totalLeadSeconds: Int = 15
    @Published public private(set) var headline: String = "Break in 15s"
    @Published public private(set) var subtitle: String = "20-20-20 Vision Rest · Look 20ft away"
    @Published public private(set) var hasHardwareNotch: Bool = false
    @Published public private(set) var topNotchInset: CGFloat = 0
    @Published public private(set) var morphProgress: CGFloat = 0.0
    @Published public private(set) var isGraceWaiting: Bool = false

    private var whisperWindow: NotchWhisperPanel?
    private var cancellables = Set<AnyCancellable>()
    private var previewTimer: Timer?
    private var resumeTimer: Timer?
    private var windowShrinkWorkItem: DispatchWorkItem?
    private var suppressedUntilNextBreak = false
    private var previousAppState: AppState = .idle
    private var activeScreenNotchWidth: CGFloat = 0

    private let compactWidth: CGFloat = 254
    private let compactStripHeight: CGFloat = 32
    private let expandedWidth: CGFloat = 322
    private let expandedStripHeight: CGFloat = 84

    private init() {
        setupObservers()
    }

    private func setupObservers() {
        TimerManager.shared.$timeRemaining
            .receive(on: RunLoop.main)
            .sink { [weak self] remaining in
                self?.evaluateTimerState(remaining: remaining, state: TimerManager.shared.state)
            }
            .store(in: &cancellables)

        TimerManager.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] newState in
                guard let self = self else { return }
                let oldState = self.previousAppState
                self.previousAppState = newState

                if case .paused = oldState, case .working = newState {
                    self.triggerCourtesyResumeIfNeeded()
                }
                self.evaluateTimerState(remaining: TimerManager.shared.timeRemaining, state: newState)
            }
            .store(in: &cancellables)

        AppSettings.shared.$notchWhisperEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                guard let self = self else { return }
                if !enabled {
                    self.isPreviewing = false
                    self.previewTimer?.invalidate()
                    self.resumeTimer?.invalidate()
                    self.hideWhisper()
                } else {
                    self.evaluateTimerState(remaining: TimerManager.shared.timeRemaining, state: TimerManager.shared.state)
                }
            }
            .store(in: &cancellables)

        AppSettings.shared.$notchWhisperLeadTime
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.evaluateTimerState(remaining: TimerManager.shared.timeRemaining, state: TimerManager.shared.state)
            }
            .store(in: &cancellables)

        TimerManager.shared.$isGraceWaitingForTyping
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.evaluateTimerState(remaining: TimerManager.shared.timeRemaining, state: TimerManager.shared.state)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .irisIdleCycleReset)
            .receive(on: RunLoop.main)
            .sink { [weak self] notif in
                guard let self = self else { return }
                let idleSecs = (notif.userInfo?["idleSeconds"] as? Double) ?? 600
                self.triggerIdleReturnedWhisper(idleSeconds: idleSecs)
            }
            .store(in: &cancellables)
    }

    private func evaluateTimerState(remaining: TimeInterval, state: AppState) {
        guard !isPreviewing else { return }
        guard AppSettings.shared.notchWhisperEnabled else {
            if isVisible { hideWhisper() }
            return
        }

        let lead = Double(max(5, AppSettings.shared.notchWhisperLeadTime))
        if case .working = state, TimerManager.shared.isWorkModeActive {
            if TimerManager.shared.isGraceWaitingForTyping && !suppressedUntilNextBreak {
                whisperMode = .countdown
                isGraceWaiting = true
                secondsRemaining = 1
                totalLeadSeconds = Int(lead)
                headline = "Finishing thought..."
                subtitle = "Typing grace · Rest on pause or +5m"
                if !isVisible {
                    showWhisper()
                }
                return
            }

            isGraceWaiting = false
            if remaining > lead {
                if remaining > lead + 2 {
                    suppressedUntilNextBreak = false
                }
                if whisperMode == .countdown && isVisible {
                    hideWhisper()
                }
                return
            }

            if !suppressedUntilNextBreak && remaining <= lead && remaining > 0 {
                let sec = max(1, Int(ceil(remaining)))
                let breakTitle = TimerManager.shared.nextBreakType.title
                whisperMode = .countdown
                secondsRemaining = sec
                totalLeadSeconds = Int(lead)
                headline = "\(breakTitle) in \(sec)s"
                subtitle = TimerManager.shared.nextBreakType == .shortBreak
                    ? "20-20-20 Vision · Rest or +5m"
                    : "Step away & stretch · Rest or +5m"

                if !isVisible {
                    showWhisper()
                }
            }
        } else {
            isGraceWaiting = false
            if case .inBreak = state {
                suppressedUntilNextBreak = false
            }
            if isVisible && (whisperMode == .countdown || !TimerManager.shared.isWorkModeActive || state == .idle) {
                hideWhisper()
            }
        }
    }

    private var isTransientMode: Bool {
        switch whisperMode {
        case .courtesyResume, .idleReturned:
            return true
        case .countdown, .preview:
            return false
        }
    }

    private func triggerIdleReturnedWhisper(idleSeconds: Double) {
        guard AppSettings.shared.notchWhisperEnabled else { return }
        guard !isPreviewing else { return }
        resumeTimer?.invalidate()
        isGraceWaiting = false
        let mins = max(1, Int(round(idleSeconds / 60.0)))
        whisperMode = .idleReturned(idleMinutes: mins)
        headline = "Cycle refreshed"
        subtitle = "Away \(mins)m · Hover to Undo reset"
        showWhisper()
        scheduleCourtesyAutoHide(delay: 5.0)
    }

    private func triggerCourtesyResumeIfNeeded() {
        guard AppSettings.shared.notchWhisperEnabled else { return }
        guard !isPreviewing else { return }

        let lead = Double(max(5, AppSettings.shared.notchWhisperLeadTime))
        guard TimerManager.shared.timeRemaining > lead else { return }

        resumeTimer?.invalidate()
        isGraceWaiting = false
        whisperMode = .courtesyResume
        headline = "Iris resumed"
        subtitle = ContextualCopyEngine.shared.courtesyResumeSubtitle(character: AppSettings.shared.activeMascot)
        showWhisper()
        scheduleCourtesyAutoHide(delay: 4.5)
    }

    private func scheduleCourtesyAutoHide(delay: TimeInterval) {
        resumeTimer?.invalidate()
        resumeTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if self.isTransientMode && !self.isExpanded && !self.isPreviewing {
                self.hideWhisper()
            }
        }
    }

    // MARK: - Preview & Interactive Controls
    public func previewWhisper(duration: TimeInterval = 10.0, expanded: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.previewWhisper(duration: duration, expanded: expanded)
            }
            return
        }
        previewTimer?.invalidate()
        resumeTimer?.invalidate()
        isPreviewing = true
        suppressedUntilNextBreak = false
        whisperMode = .preview
        let lead = max(5, AppSettings.shared.notchWhisperLeadTime)
        secondsRemaining = lead
        totalLeadSeconds = lead
        headline = "Break in \(lead)s"
        subtitle = "Look 20ft away · Rest or +5m"
        isExpanded = expanded
        showWhisper()

        previewTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            self?.cancelPreview()
        }
    }

    public func cancelPreview() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.cancelPreview()
            }
            return
        }
        previewTimer?.invalidate()
        previewTimer = nil
        isPreviewing = false
        isExpanded = false

        let remaining = TimerManager.shared.timeRemaining
        let lead = Double(max(5, AppSettings.shared.notchWhisperLeadTime))
        if AppSettings.shared.notchWhisperEnabled && TimerManager.shared.state == .working && remaining <= lead && remaining > 0 {
            evaluateTimerState(remaining: remaining, state: TimerManager.shared.state)
        } else {
            hideWhisper()
        }
    }

    public func setExpanded(_ expanded: Bool) {
        guard isVisible else { return }
        if isExpanded == expanded { return }

        windowShrinkWorkItem?.cancel()
        windowShrinkWorkItem = nil

        if expanded {
            resumeTimer?.invalidate()
            updateWindowFrame(expanded: true)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.74)) {
                isExpanded = true
            }
        } else {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                isExpanded = false
            }
            if isTransientMode && !isPreviewing {
                scheduleCourtesyAutoHide(delay: 1.5)
            }
            let shrink = DispatchWorkItem { [weak self] in
                guard let self = self, !self.isExpanded, self.isVisible else { return }
                self.updateWindowFrame(expanded: false)
            }
            windowShrinkWorkItem = shrink
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26, execute: shrink)
        }
    }

    public func triggerBreakNow() {
        HapticFeedbackService.shared.buttonTap()
        isPreviewing = false
        previewTimer?.invalidate()
        hideWhisper()
        TimerManager.shared.triggerBreak(type: TimerManager.shared.nextBreakType)
    }

    public func snoozeFiveMinutes() {
        HapticFeedbackService.shared.buttonTap()
        let wasPreview = isPreviewing
        isPreviewing = false
        previewTimer?.invalidate()
        suppressedUntilNextBreak = false
        if !wasPreview && StatsManager.shared.remainingSnoozesToday <= 0 {
            return
        }
        hideWhisper()
        _ = TimerManager.shared.snoozeBreak(seconds: 300)
    }

    public func undoIdleReset() {
        HapticFeedbackService.shared.buttonTap()
        isPreviewing = false
        previewTimer?.invalidate()
        resumeTimer?.invalidate()
        hideWhisper()
        TimerManager.shared.undoIdleCycleReset()
    }

    public func dismissCurrentCycle() {
        HapticFeedbackService.shared.buttonTap()
        isPreviewing = false
        previewTimer?.invalidate()
        resumeTimer?.invalidate()
        suppressedUntilNextBreak = true
        hideWhisper()
    }

    // MARK: - Window Management & Notch Geometry
    private func preferredNotchScreen() -> NSScreen? {
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func configureGeometry(for screen: NSScreen) {
        let topInset = screen.safeAreaInsets.top
        if topInset > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            hasHardwareNotch = true
            topNotchInset = topInset
            activeScreenNotchWidth = max(160, screen.frame.width - leftArea.width - rightArea.width)
        } else {
            hasHardwareNotch = false
            topNotchInset = 0
            activeScreenNotchWidth = 0
        }
    }

    private func targetFrame(for screen: NSScreen, expanded: Bool) -> NSRect {
        let baseW: CGFloat = expanded ? expandedWidth : compactWidth
        let width: CGFloat = hasHardwareNotch ? max(baseW, activeScreenNotchWidth + 64) : baseW
        let stripH: CGFloat = expanded ? expandedStripHeight : compactStripHeight
        let totalHeight = topNotchInset + stripH + 14 // Extra 14pt bottom margin for soft shadow

        let x = screen.frame.midX - (width / 2.0)
        let y = screen.frame.maxY - totalHeight
        return NSRect(x: x, y: y, width: width, height: totalHeight)
    }

    private func updateWindowFrame(expanded: Bool) {
        guard let window = whisperWindow,
              let screen = window.screen ?? preferredNotchScreen() else { return }
        configureGeometry(for: screen)
        let frame = targetFrame(for: screen, expanded: expanded)
        window.setFrame(frame, display: true, animate: false)
    }

    private func showWhisper() {
        guard let screen = preferredNotchScreen() else { return }
        configureGeometry(for: screen)

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if let existing = whisperWindow, existing.screen == screen {
            isVisible = true
            let frame = targetFrame(for: screen, expanded: isExpanded)
            existing.ignoresMouseEvents = false
            existing.setFrame(frame, display: true)
            existing.alphaValue = 1.0
            existing.orderFrontRegardless()
            if reduceMotion {
                morphProgress = 1.0
            } else {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                    morphProgress = 1.0
                }
            }
            return
        } else if let staleWindow = whisperWindow {
            whisperWindow = nil
            staleWindow.orderOut(nil)
        }

        let frame = targetFrame(for: screen, expanded: isExpanded)
        let panel = NotchWhisperPanel(
            contentRect: screen.localContentRect(forGlobalRect: frame),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.alphaValue = 1.0

        morphProgress = reduceMotion ? 1.0 : 0.02
        let hosting = NSHostingView(rootView: NotchWhisperView(controller: self))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting

        self.whisperWindow = panel
        self.isVisible = true
        panel.orderFrontRegardless()

        if !reduceMotion {
            DispatchQueue.main.async { [weak self] in
                withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                    self?.morphProgress = 1.0
                }
            }
        }
    }

    public func hideWhisper() {
        previewTimer?.invalidate()
        previewTimer = nil
        resumeTimer?.invalidate()
        resumeTimer = nil
        windowShrinkWorkItem?.cancel()
        windowShrinkWorkItem = nil

        guard isVisible || whisperWindow != nil else { return }
        isVisible = false
        isExpanded = false

        guard let win = whisperWindow else { return }
        whisperWindow = nil
        win.ignoresMouseEvents = true

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            morphProgress = 0.0
            win.orderOut(nil)
            return
        }

        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
            morphProgress = 0.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
            if self?.whisperWindow !== win {
                win.orderOut(nil)
            }
        }
    }
}

// MARK: - Notch Whisper SwiftUI Surface
final class NotchWhisperViewModel: ObservableObject {
    @Published var pulseOpacity: Double = 0.75
}

struct NotchWhisperView: View {
    @ObservedObject var controller: NotchWhisperController
    @ObservedObject var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @StateObject private var vm = NotchWhisperViewModel()

    private var accentColor: Color {
        if controller.isGraceWaiting {
            return PlayfulColor.secondary
        }
        switch controller.whisperMode {
        case .courtesyResume:
            return PlayfulColor.skyBlue
        case .idleReturned:
            return PlayfulColor.grape
        case .countdown:
            return controller.secondsRemaining <= 5 ? PlayfulColor.secondary : PlayfulColor.mintGreen
        case .preview:
            return PlayfulColor.mintGreen
        }
    }

    private var isTransientMode: Bool {
        switch controller.whisperMode {
        case .courtesyResume, .idleReturned:
            return true
        case .countdown, .preview:
            return false
        }
    }

    private var companionOffSymbol: String {
        switch controller.whisperMode {
        case .courtesyResume:
            return "checkmark.circle.fill"
        case .idleReturned:
            return "sparkles"
        case .countdown, .preview:
            return "eye.fill"
        }
    }

    private var stripHeight: CGFloat {
        controller.isExpanded ? 84 : 32
    }

    private var totalLipHeight: CGFloat {
        controller.topNotchInset + stripHeight
    }

    private var leadProgress: Double {
        let total = Double(max(1, controller.totalLeadSeconds))
        return min(1.0, max(0.0, Double(controller.secondsRemaining) / total))
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            VStack(spacing: 0) {
                if controller.topNotchInset > 0 {
                    Spacer()
                        .frame(height: controller.topNotchInset)
                }

                if controller.isExpanded {
                    expandedContent
                        .frame(height: 84)
                } else {
                    compactContent
                        .frame(height: 32)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: totalLipHeight, alignment: .top)
            .background(
                NotchLipShape(
                    topEarRadius: 9,
                    bottomCornerRadius: controller.isExpanded ? 20 : 15
                )
                .fill(Color(red: 0.04, green: 0.045, blue: 0.06))
            )
            .overlay(
                NotchLipShape(
                    topEarRadius: 9,
                    bottomCornerRadius: controller.isExpanded ? 20 : 15
                )
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.clear,
                            accentColor.opacity(controller.isExpanded ? 0.50 : 0.30)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.0
                )
            )
            .shadow(color: Color.black.opacity(0.45), radius: controller.isExpanded ? 14 : 8, y: 4)
            .scaleEffect(
                x: reduceMotion ? 1.0 : (0.76 + 0.24 * controller.morphProgress),
                y: reduceMotion ? 1.0 : max(0.08, controller.morphProgress),
                anchor: .top
            )
            .opacity(reduceMotion ? (controller.isVisible ? 1.0 : 0.0) : Double(controller.morphProgress))
            .blur(radius: reduceMotion ? 0 : (1.0 - controller.morphProgress) * 5.0)
            .onHover { hovering in
                controller.setExpanded(hovering)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    vm.pulseOpacity = 1.0
                }
            }
        }
    }

    private var compactContent: some View {
        HStack(spacing: 8) {
            if settings.companionEnabled {
                IrisMascotView(
                    size: 19,
                    mood: isTransientMode ? .celebrating : .encouraging,
                    character: settings.activeMascot
                )
                .frame(width: 22, height: 22)
            } else {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.18))
                        .frame(width: 22, height: 22)
                    Image(systemName: companionOffSymbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(accentColor)
                }
                .frame(width: 22, height: 22)
            }

            Text(controller.headline)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? .none : .spring(response: 0.26, dampingFraction: 0.8), value: controller.headline)
                .lineLimit(1)

            Spacer(minLength: 4)

            if isTransientMode {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(accentColor)
            } else if controller.isGraceWaiting {
                Image(systemName: "keyboard.badge.ellipsis")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(accentColor)
                    .opacity(vm.pulseOpacity)
            } else {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.18), lineWidth: 2)
                        .frame(width: 14, height: 14)

                    Circle()
                        .trim(from: 0, to: leadProgress)
                        .stroke(accentColor.opacity(vm.pulseOpacity), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 14, height: 14)
                        .rotationEffect(.degrees(-90))
                }
            }
        }
        .padding(.horizontal, 18)
    }

    private var expandedContent: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                if settings.companionEnabled {
                    IrisMascotView(
                        size: 30,
                        mood: isTransientMode ? .celebrating : .encouraging,
                        character: settings.activeMascot
                    )
                    .frame(width: 34, height: 34)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(accentColor.opacity(0.18))
                            .frame(width: 34, height: 34)
                        Image(systemName: companionOffSymbol)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(accentColor)
                    }
                    .frame(width: 34, height: 34)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(spacing: 6) {
                        Text(controller.headline)
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                            .animation(reduceMotion ? .none : .spring(response: 0.26, dampingFraction: 0.8), value: controller.headline)

                        if settings.companionEnabled {
                            Text(settings.activeMascot.name.uppercased())
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .tracking(0.8)
                                .foregroundColor(accentColor)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous).fill(accentColor.opacity(0.18)))
                        }
                    }

                    Text(controller.subtitle)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.72))
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                Button(action: {
                    controller.dismissCurrentCycle()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(Color.white.opacity(0.72))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: PlayfulRadius.tiny, style: .continuous).fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }

            // Quick Whisper Action Row (Hero Capsule CTA + Uniform Squircle Secondary)
            HStack(spacing: 8) {
                if case .idleReturned = controller.whisperMode {
                    Button(action: {
                        controller.undoIdleReset()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Undo Reset")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(accentColor.opacity(0.88)))
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        controller.dismissCurrentCycle()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Keep Fresh")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white.opacity(0.88))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous).fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(action: {
                        controller.triggerBreakNow()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Rest Now")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(accentColor.opacity(0.88)))
                    }
                    .buttonStyle(.plain)

                    let canSnooze = controller.isPreviewing || StatsManager.shared.remainingSnoozesToday > 0
                    Button(action: {
                        controller.snoozeFiveMinutes()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "moon.zzz.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(canSnooze ? "Snooze 5m" : "0 Left")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white.opacity(canSnooze ? 0.88 : 0.42))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous).fill(Color.white.opacity(canSnooze ? 0.12 : 0.06)))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSnooze)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
    }
}
