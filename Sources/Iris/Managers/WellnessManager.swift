import Foundation
import Combine
import AppKit
import SwiftUI

final class WellnessReminderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var onScrollWheel: ((NSEvent) -> Void)?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func scrollWheel(with event: NSEvent) {
        onScrollWheel?(event)
    }
}

/// Filters pointer hits out of the transparent rise headroom below settled floating pills
/// so clicks underneath pass straight through to underlying desktop windows.
final class PassthroughWellnessHostingView<Content: View>: NSHostingView<Content> {
    var settledBandHeight: CGFloat = 0

    override func hitTest(_ point: NSPoint) -> NSView? {
        if settledBandHeight > 0 {
            let local = convert(point, from: superview)
            let activeMinY = max(0, bounds.height - settledBandHeight)
            if local.y < activeMinY {
                return nil
            }
        }
        return super.hitTest(point)
    }
}

public final class WellnessManager: ObservableObject {
    public static let shared = WellnessManager()

    @Published public var activeMicroNotification: String?
    @Published public var activeReminders: [WellnessReminderItem] = []
    @Published public private(set) var isPreviewActive: Bool = false
    @Published public private(set) var isPositionPreviewPinned: Bool = false
    @Published public private(set) var gracefulOrbExitToken: UUID? = nil
    private var batchTotalCount: Int = 1
    private var pendingQueue: [WellnessReminderItem] = []
    private var queueWorkItem: DispatchWorkItem?

    private var cancellables = Set<AnyCancellable>()
    private var reminderWindow: WellnessReminderPanel?
    private var windowToken = UUID()
    private var dismissTimer: Timer?
    private var baseWindowOrigin: NSPoint?
    private var trackpadSwipeOffsetX: CGFloat = 0
    private var isSwipeDismissing = false
    private var trackpadSnapBackWork: DispatchWorkItem?

    private var positionCancellables = Set<AnyCancellable>()

    private init() {
        restartTimers()

        // Automatically reload timers ONLY when actual wellness intervals or toggles change
        Publishers.MergeMany([
            AppSettings.shared.$blinkReminderEnabled.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$blinkReminderInterval.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$postureReminderEnabled.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$postureReminderInterval.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$waterReminderEnabled.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$waterReminderInterval.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$stretchReminderEnabled.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$stretchReminderInterval.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$deepBreathReminderEnabled.map { _ in () }.eraseToAnyPublisher(),
            AppSettings.shared.$deepBreathReminderInterval.map { _ in () }.eraseToAnyPublisher()
        ])
        .dropFirst(10) // Drop initial emissions from the 10 merged publishers
        .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
        .sink { [weak self] _ in
            self?.restartTimers()
        }
        .store(in: &positionCancellables)

        // Real-time window repositioning when position sliders change
        AppSettings.shared.$wellnessVerticalPosition
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateWindowPosition(animated: false)
            }
            .store(in: &positionCancellables)

        AppSettings.shared.$wellnessHorizontalPosition
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateWindowPosition(animated: false)
            }
            .store(in: &positionCancellables)

        AppSettings.shared.$wellnessPopupSize
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.reminderWindow != nil, !self.activeReminders.isEmpty else { return }
                self.showFloatingWindow()
            }
            .store(in: &positionCancellables)

        AppSettings.shared.$wellnessPopupScale
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.reminderWindow != nil, !self.activeReminders.isEmpty else { return }
                self.showFloatingWindow()
            }
            .store(in: &positionCancellables)

        NotificationCenter.default.publisher(for: .irisIdleCycleReset)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.restartTimers()
            }
            .store(in: &positionCancellables)
    }

    public func restartTimers() {
        cancellables.removeAll()

        let settings = AppSettings.shared

        // 1. Blink Timer
        if settings.blinkReminderEnabled {
            let interval = max(10.0, settings.blinkReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerBlinkReminder() }
                .store(in: &cancellables)
        }

        // 2. Posture Timer
        if settings.postureReminderEnabled {
            let interval = max(10.0, settings.postureReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerPostureReminder() }
                .store(in: &cancellables)
        }

        // 3. Water Timer
        if settings.waterReminderEnabled {
            let interval = max(10.0, settings.waterReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerWaterReminder() }
                .store(in: &cancellables)
        }

        // 4. Stretch Timer
        if settings.stretchReminderEnabled {
            let interval = max(10.0, settings.stretchReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerStretchReminder() }
                .store(in: &cancellables)
        }

        // 5. Deep Breath Timer
        if settings.deepBreathReminderEnabled {
            let interval = max(10.0, settings.deepBreathReminderInterval)
            Timer.publish(every: interval, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.triggerDeepBreathReminder() }
                .store(in: &cancellables)
        }
    }

    public func triggerAllRemindersPreview() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.triggerAllRemindersPreview()
            }
            return
        }
        isPositionPreviewPinned = false
        gracefulOrbExitToken = nil
        isPreviewActive = true
        activeReminders.removeAll()

        let kindsAndIcons: [(kind: String, icon: String)] = [
            ("posture", "figure.walk"),
            ("water", "drop.fill"),
            ("blink", "eye.fill"),
            ("stretch", "figure.stand"),
            ("breath", "wind")
        ]
        let allItems: [WellnessReminderItem] = kindsAndIcons.map { entry in
            let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: entry.kind)
            return WellnessReminderItem(title: headline, icon: entry.icon, kind: entry.kind)
        }

        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        batchTotalCount = allItems.count
        AudioPlayerService.shared.playBreakEnd(theme: AppSettings.shared.soundTheme, force: true)
        HapticFeedbackService.shared.wellnessAlert()
        activeReminders = allItems
        activeMicroNotification = "All wellness popups"

        showFloatingWindow()

        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: false) { [weak self] _ in
            self?.dismissAll()
        }
    }

    private func triggerSinglePreview(_ item: WellnessReminderItem) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.triggerSinglePreview(item)
            }
            return
        }
        isPositionPreviewPinned = false
        gracefulOrbExitToken = nil
        isPreviewActive = true
        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        batchTotalCount = 1
        activeReminders.removeAll()
        presentReminder(item: item)
    }

    public func triggerBlinkReminder(isPreview: Bool = false) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "blink")
        let item = WellnessReminderItem(title: headline, icon: "eye.fill", kind: "blink")
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerPostureReminder(isPreview: Bool = false) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "posture")
        let item = WellnessReminderItem(title: headline, icon: "figure.walk", kind: "posture")
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerWaterReminder(isPreview: Bool = false) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "water")
        let item = WellnessReminderItem(title: headline, icon: "drop.fill", kind: "water")
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerStretchReminder(isPreview: Bool = false) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "stretch")
        let item = WellnessReminderItem(title: headline, icon: "figure.stand", kind: "stretch")
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerDeepBreathReminder(isPreview: Bool = false) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "breath")
        let item = WellnessReminderItem(title: headline, icon: "wind", kind: "breath")
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    private func playReminderSound(for kind: String) {
        switch kind {
        case "blink":
            AudioPlayerService.shared.playBlinkReminder()
        case "posture", "stretch":
            AudioPlayerService.shared.playPostureReminder()
        case "water":
            AudioPlayerService.shared.playBreakStart(theme: "bell")
        case "breath":
            AudioPlayerService.shared.playTick()
        default:
            AudioPlayerService.shared.playBlinkReminder()
        }
    }

    /// Pure, testable queue/stack insertion helper: Glass Pill & Glass Orb stack co-due reminders automatically;
    /// overflow > 5 or non-stacking presentation queues sequentially behind `pendingQueue`.
    public static func enqueueReminder(
        _ item: WellnessReminderItem,
        into active: inout [WellnessReminderItem],
        batchTotal: inout Int,
        pendingQueue: inout [WellnessReminderItem],
        stackAutomatically: Bool
    ) -> Bool {
        if active.isEmpty {
            active = [item]
            batchTotal = 1
            return false // initial presentation, not stacked append
        }

        if stackAutomatically {
            // Avoid stacking duplicate kind unless updating pending slot
            if active.first?.kind == item.kind {
                return true
            }
            active.removeAll { $0.kind == item.kind }
            pendingQueue.removeAll { $0.kind == item.kind }
            if active.count < 5 {
                active.append(item)
                batchTotal = max(batchTotal, active.count)
            } else {
                pendingQueue.append(item)
            }
            return true
        } else {
            pendingQueue.removeAll { $0.kind == item.kind }
            pendingQueue.append(item)
            return false
        }
    }

    public func presentReminder(item: WellnessReminderItem) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.presentReminder(item: item)
            }
            return
        }

        // Suppress automatic wellness reminders unless actively working and not in onboarding, meeting, or break
        if !isPreviewActive {
            guard !OnboardingManager.shared.isPresenting else { return }
            guard TimerManager.shared.isWorkModeActive else { return }
            guard case .working = TimerManager.shared.state else { return }
            if MeetingDetector.shared.isMeetingOrRecordingActive { return }

            if !activeReminders.isEmpty {
                let didAppendToActive = Self.enqueueReminder(
                    item,
                    into: &activeReminders,
                    batchTotal: &batchTotalCount,
                    pendingQueue: &pendingQueue,
                    stackAutomatically: true
                )
                if didAppendToActive {
                    activeMicroNotification = item.title
                    showFloatingWindow()
                }
                return
            }
            batchTotalCount = 1
        }

        playReminderSound(for: item.kind)
        HapticFeedbackService.shared.wellnessAlert()
        activeReminders = [item]
        activeMicroNotification = item.title

        showFloatingWindow()

        // Card, Pill & Glass Orb hosts own their hover-pausable countdown timers.
        dismissTimer?.invalidate()
        dismissTimer = nil
        if isPreviewActive {
            dismissTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: false) { [weak self] _ in
                self?.dismissAll()
            }
        }
    }

    public func completeReminder(_ item: WellnessReminderItem) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.completeReminder(item)
            }
            return
        }
        HapticFeedbackService.shared.buttonTap()
        if !isPreviewActive {
            StatsManager.shared.recordWellnessCompleted(kind: item.kind)
        }
        activeReminders.removeAll { $0.id == item.id }
        if activeReminders.isEmpty {
            finishCurrentAndAdvanceQueue()
        } else {
            showFloatingWindow()
        }
    }

    public func completeTinyWin(_ item: WellnessReminderItem, immediateWindowClose: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.completeTinyWin(item, immediateWindowClose: immediateWindowClose)
            }
            return
        }
        HapticFeedbackService.shared.buttonTap()
        let progressionStep = max(1, batchTotalCount - activeReminders.count + 1, StatsManager.shared.completedPillarsToday.count + 1)
        AudioPlayerService.shared.playTinyWinChime(step: min(5, progressionStep))
        if !isPreviewActive {
            StatsManager.shared.recordWellnessCompleted(kind: item.kind)
        }
        activeReminders.removeAll { $0.id == item.id }
        if activeReminders.isEmpty {
            finishCurrentAndAdvanceQueue(immediateWindowClose: immediateWindowClose)
        } else {
            showFloatingWindow()
        }
    }

    public func parkUnattendedPillAndAdvanceQueue(_ item: WellnessReminderItem) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.parkUnattendedPillAndAdvanceQueue(item)
            }
            return
        }
        let metrics = WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale)
        let geom = GlassPillGeometry(metrics: metrics)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let pillScreenCenter: CGPoint?
        if let win = reminderWindow {
            pillScreenCenter = CGPoint(
                x: win.frame.midX,
                y: win.frame.maxY - WellnessReminderFloatingView.verticalInset - 8 - (geom.h * 0.5)
            )
        } else {
            pillScreenCenter = nil
        }

        ParkedOrbWindowController.shared.flyAndPark(
            item: item,
            fromScreenPoint: pillScreenCenter,
            screen: reminderWindow?.screen,
            metrics: metrics,
            isPreview: isPreviewActive,
            reduceMotion: reduceMotion
        )

        activeReminders.removeAll { $0.id == item.id }
        if activeReminders.isEmpty {
            finishCurrentAndAdvanceQueue(immediateWindowClose: true)
        } else {
            showFloatingWindow()
        }
    }

    public func autoDismissCurrentReminder(immediateWindowClose: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.autoDismissCurrentReminder(immediateWindowClose: immediateWindowClose)
            }
            return
        }
        finishCurrentAndAdvanceQueue(immediateWindowClose: immediateWindowClose)
    }

    private func finishCurrentAndAdvanceQueue(immediateWindowClose: Bool = false) {
        let nextQueued = pendingQueue.isEmpty ? nil : pendingQueue.removeFirst()
        dismissWindowOnly(immediate: immediateWindowClose)
        if let next = nextQueued {
            let work = DispatchWorkItem { [weak self] in
                self?.presentReminder(item: next)
            }
            queueWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: work)
        }
    }

    public func dismissAll(clearAllParked: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.dismissAll(clearAllParked: clearAllParked)
            }
            return
        }
        if clearAllParked {
            ParkedOrbWindowController.shared.dismissAll()
        } else {
            ParkedOrbWindowController.shared.clearPreviewOrbs()
        }
        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        queueWorkItem = nil
        batchTotalCount = 1
        dismissWindowOnly(immediate: false)
    }

    private func dismissWindowOnly(immediate: Bool = false) {
        activeReminders.removeAll()
        activeMicroNotification = nil
        isPreviewActive = false
        isPositionPreviewPinned = false
        gracefulOrbExitToken = nil
        dismissTimer?.invalidate()

        trackpadSnapBackWork?.cancel()
        trackpadSnapBackWork = nil
        trackpadSwipeOffsetX = 0
        isSwipeDismissing = false
        baseWindowOrigin = nil

        guard let win = reminderWindow else { return }
        self.reminderWindow = nil
        win.ignoresMouseEvents = true

        if immediate {
            win.alphaValue = 0.0
            win.orderOut(nil)
            win.contentView = nil
            return
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.18 : 0.24
            win.animator().alphaValue = 0.0
        }, completionHandler: {
            win.orderOut(nil)
            win.contentView = nil
        })
    }

    // MARK: - Right-Swipe to Dismiss (Trackpad 2-Finger Scroll Swipe + Click-Drag)
    public func handleTrackpadScroll(event: NSEvent) {
        guard !isSwipeDismissing,
              let win = reminderWindow,
              let base = baseWindowOrigin else { return }

        // Ignore post-flick OS inertia so momentum never dismisses subsequent popups
        guard event.momentumPhase.isEmpty else { return }

        let dx = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
        let dy = event.scrollingDeltaY

        if event.phase == .ended || event.phase == .cancelled {
            finalizeTrackpadSwipe(win: win, base: base)
            return
        }

        guard abs(dx) > abs(dy) * 0.45 || trackpadSwipeOffsetX > 4 else { return }

        trackpadSnapBackWork?.cancel()
        trackpadSwipeOffsetX = max(-14, trackpadSwipeOffsetX + dx)

        let alpha = max(0.18, 1.0 - max(0, trackpadSwipeOffsetX) / 185.0)
        win.setFrameOrigin(NSPoint(x: base.x + trackpadSwipeOffsetX, y: base.y))
        win.alphaValue = alpha

        if trackpadSwipeOffsetX >= 82 {
            dismissBySwipingRight()
            return
        }

        // Legacy scroll devices without phase need an idle snap-back
        if event.phase.isEmpty {
            let work = DispatchWorkItem { [weak self] in
                guard let self = self, !self.isSwipeDismissing,
                      let currentWin = self.reminderWindow,
                      let currentBase = self.baseWindowOrigin else { return }
                self.finalizeTrackpadSwipe(win: currentWin, base: currentBase)
            }
            trackpadSnapBackWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: work)
        }
    }

    private func finalizeTrackpadSwipe(win: NSWindow, base: NSPoint) {
        trackpadSnapBackWork?.cancel()
        if trackpadSwipeOffsetX >= 45 {
            dismissBySwipingRight()
        } else {
            trackpadSwipeOffsetX = 0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.22
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                win.animator().setFrameOrigin(base)
                win.animator().alphaValue = 1.0
            }
        }
    }

    public func dismissBySwipingRight(fromDragOffset dragOffset: CGFloat = 0) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.dismissBySwipingRight(fromDragOffset: dragOffset)
            }
            return
        }
        guard !isSwipeDismissing else { return }
        isSwipeDismissing = true
        trackpadSnapBackWork?.cancel()
        dismissTimer?.invalidate()
        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        queueWorkItem = nil
        batchTotalCount = 1

        HapticFeedbackService.shared.buttonTap()

        guard let win = reminderWindow else {
            activeReminders.removeAll()
            activeMicroNotification = nil
            isPreviewActive = false
            isSwipeDismissing = false
            return
        }

        let startOrigin = win.frame.origin
        let flyX = startOrigin.x + max(180, 240 - dragOffset)
        let activeToken = windowToken
        win.ignoresMouseEvents = true
        self.reminderWindow = nil
        self.activeReminders.removeAll()
        self.activeMicroNotification = nil
        self.isPreviewActive = false

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = reduceMotion ? 0.18 : 0.24
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            if !reduceMotion {
                win.animator().setFrameOrigin(NSPoint(x: flyX, y: startOrigin.y))
            }
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            win.orderOut(nil)
            win.contentView = nil
            guard self?.windowToken == activeToken else { return }
            self?.trackpadSwipeOffsetX = 0
            self?.isSwipeDismissing = false
            self?.baseWindowOrigin = nil
        })
    }

    public func setPositionDragging(_ isDragging: Bool) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.setPositionDragging(isDragging)
            }
            return
        }
        isPositionPreviewPinned = isDragging
        if isDragging && (reminderWindow == nil || activeReminders.isEmpty) {
            gracefulOrbExitToken = nil
            isPreviewActive = true
            batchTotalCount = 1
            pendingQueue.removeAll()
            queueWorkItem?.cancel()
            presentReminder(item: WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink"))
        } else if reminderWindow != nil {
            updateWindowPosition(animated: false)
        }
    }

    public func togglePreview() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.togglePreview()
            }
            return
        }
        if isPreviewActive && reminderWindow != nil {
            let style = ReminderAnimationStyle.fromStoredValue(AppSettings.shared.reminderAnimation) ?? .glassPill
            if style == .glassOrb && gracefulOrbExitToken == nil {
                isPositionPreviewPinned = false
                gracefulOrbExitToken = UUID()
            } else {
                dismissAll()
            }
        } else {
            isPositionPreviewPinned = false
            gracefulOrbExitToken = nil
            isPreviewActive = true
            batchTotalCount = 1
            pendingQueue.removeAll()
            queueWorkItem?.cancel()
            presentReminder(item: WellnessReminderItem(title: "Blink your eyes gently", icon: "eye.fill", kind: "blink"))
        }
    }

    public func updateWindowPosition(animated: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.updateWindowPosition(animated: animated)
            }
            return
        }
        guard let win = reminderWindow,
              let screen = Self.resolveTargetScreen(preferred: win.screen) else {
            ParkedOrbWindowController.shared.repositionDockIfVisible()
            return
        }
        let anim = AppSettings.shared.reminderAnimation
        let metrics = WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale)
        let insets = Self.frameInsets(for: anim)
        let activeKind = activeReminders.first?.kind ?? "blink"
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let panelSize = Self.panelSize(for: win.contentView, reminderAnimation: anim, scale: AppSettings.shared.wellnessPopupScale)

        let style = ReminderAnimationStyle.fromStoredValue(anim) ?? .glassPill
        let glassPillTravel = (style == .glassPill && !reduceMotion && !isPositionPreviewPinned)
            ? GlassPillGeometry(metrics: metrics).riseTravel
            : 0
        let targetFrame: NSRect
        if style == .glassOrb && activeKind == "posture" && !reduceMotion && panelSize.height > (metrics.orbDiameter * 1.5 + 36) {
            let settledSize = NSSize(width: panelSize.width, height: max(84, WellnessReminderFloatingView.verticalInset * 2 + metrics.orbDiameter * 1.44))
            let settledFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: settledSize,
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            let travel = Self.computeOrbTravelDistance(
                settledFrame: settledFrame,
                visibleFrame: screen.visibleFrame,
                kind: activeKind,
                reduceMotion: reduceMotion,
                desiredTravelDistance: metrics.postureRiseTravelDistance,
                cardInsets: insets
            )
            targetFrame = NSRect(
                x: settledFrame.origin.x,
                y: settledFrame.origin.y - travel,
                width: settledFrame.width,
                height: settledSize.height + travel
            )
        } else if style == .glassPill && glassPillTravel > 0 && panelSize.height > glassPillTravel + 40 {
            let settledHeight = max(84, panelSize.height - glassPillTravel)
            let settledFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: NSSize(width: panelSize.width, height: settledHeight),
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            targetFrame = NSRect(
                x: settledFrame.origin.x,
                y: settledFrame.origin.y - glassPillTravel,
                width: panelSize.width,
                height: panelSize.height
            )
        } else {
            targetFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: panelSize,
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
        }
        updateBaseOriginIfNeeded(targetFrame.origin)
        let allowAnimation = animated && !reduceMotion
        win.setFrame(targetFrame, display: true, animate: allowAnimation)
        ParkedOrbWindowController.shared.repositionDockIfVisible()

        if isPreviewActive {
            dismissTimer?.invalidate()
            dismissTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: false) { [weak self] _ in
                self?.dismissAll()
            }
        }
    }

    /// Desired visual gap between the floating card's outer edge and `screen.visibleFrame` (16-20pt range).
    public static let visualCardEdgeMargin: CGFloat = 18

    /// Updates panel height when multi-line headline wraps, anchored at the top edge so the popup grows
    /// smoothly downward without drifting toward the menu bar or notch.
    public func updatePreferredWindowHeight(_ height: CGFloat) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.updatePreferredWindowHeight(height)
            }
            return
        }
        guard !isSwipeDismissing,
              let win = reminderWindow,
              let screen = Self.resolveTargetScreen(preferred: win.screen) else { return }

        let style = ReminderAnimationStyle.fromStoredValue(AppSettings.shared.reminderAnimation) ?? .glassPill
        let metrics = WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let glassPillTravel = (style == .glassPill && !reduceMotion && !isPositionPreviewPinned)
            ? GlassPillGeometry(metrics: metrics).riseTravel
            : 0

        let targetHeight = max(84, ceil(height))
        let insets = Self.frameInsets(for: AppSettings.shared.reminderAnimation)
        if style == .glassPill {
            let panelSize = Self.panelSize(for: win.contentView, reminderAnimation: AppSettings.shared.reminderAnimation, scale: AppSettings.shared.wellnessPopupScale)
            let targetWidth = panelSize.width
            guard abs(win.frame.height - targetHeight) > 1.0 || abs(win.frame.width - targetWidth) > 1.0 else { return }
            let settledH = max(84, targetHeight - glassPillTravel)
            let settledFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: NSSize(width: targetWidth, height: settledH),
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            let updatedFrame = NSRect(
                x: settledFrame.origin.x,
                y: settledFrame.origin.y - glassPillTravel,
                width: targetWidth,
                height: settledH + glassPillTravel
            )
            baseWindowOrigin = updatedFrame.origin
            win.setFrame(updatedFrame, display: true, animate: false)
            return
        }

        guard abs(win.frame.height - targetHeight) > 1.0 else { return }

        let clearLeft = max(0, Self.visualCardEdgeMargin - insets.left)
        let clearRight = max(0, Self.visualCardEdgeMargin - insets.right)
        let clearTop = max(0, Self.visualCardEdgeMargin - insets.top)
        let clearBottom = max(0, Self.visualCardEdgeMargin - insets.bottom)

        let visible = screen.visibleFrame
        let clampedTop = min(win.frame.maxY, visible.maxY - clearTop)
        let clampedY: CGFloat
        if style == .glassPill && glassPillTravel > 0 {
            let settledH = max(84, targetHeight - glassPillTravel)
            let settledMinY = max(visible.minY + clearBottom, clampedTop - settledH)
            clampedY = settledMinY - glassPillTravel
        } else {
            clampedY = max(visible.minY + clearBottom, clampedTop - targetHeight)
        }
        let clampedX = min(
            max(visible.minX + clearLeft, win.frame.origin.x),
            max(visible.minX + clearLeft, visible.maxX - win.frame.width - clearRight)
        )
        let updatedFrame = NSRect(x: round(clampedX), y: round(clampedY), width: win.frame.width, height: targetHeight)
        baseWindowOrigin = updatedFrame.origin
        win.setFrame(updatedFrame, display: true, animate: false)
    }

    public static func resolveTargetScreen(preferred: NSScreen? = nil) -> NSScreen? {
        if let preferred, NSScreen.screens.contains(where: { $0 == preferred }) {
            return preferred
        }
        let mouseLocation = NSEvent.mouseLocation
        if let cursorScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) {
            return cursorScreen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    /// Computes a notch- and Dock-safe frame strictly inside `visibleFrame` across any display coordinate space,
    /// preserving ~18pt visual clearance between the card perimeter and `visibleFrame`.
    public static func computeWindowFrame(
        visibleFrame: NSRect,
        windowSize: NSSize,
        horizontalPosition: Double,
        verticalPosition: Double,
        cardInsets: NSEdgeInsets = NSEdgeInsets(
            top: WellnessReminderFloatingView.verticalInset,
            left: WellnessReminderFloatingView.horizontalInset,
            bottom: WellnessReminderFloatingView.verticalInset,
            right: WellnessReminderFloatingView.horizontalInset
        )
    ) -> NSRect {
        let clearLeft = max(0, visualCardEdgeMargin - cardInsets.left)
        let clearRight = max(0, visualCardEdgeMargin - cardInsets.right)
        let topClearance = max(0, visualCardEdgeMargin - cardInsets.top)
        let bottomClearance = max(0, visualCardEdgeMargin - cardInsets.bottom)

        let minX = visibleFrame.minX + clearLeft
        let maxX = max(minX, visibleFrame.maxX - windowSize.width - clearRight)
        let clampedH = min(max(CGFloat(horizontalPosition), 0.0), 1.0)
        let x = minX + (maxX - minX) * clampedH

        let minY = visibleFrame.minY + bottomClearance
        let maxY = max(minY, visibleFrame.maxY - topClearance - windowSize.height)
        let clampedV = min(max(CGFloat(verticalPosition), 0.0), 1.0)
        let y = maxY - (maxY - minY) * clampedV

        return NSRect(x: round(x), y: round(y), width: windowSize.width, height: windowSize.height)
    }

    /// Computes safe vertical rise travel distance (120-160pt by popup size, compressed cleanly within `visibleFrame` near bottom edge).
    public static func computeOrbTravelDistance(
        settledFrame: NSRect,
        visibleFrame: NSRect,
        kind: String,
        reduceMotion: Bool,
        desiredTravelDistance: CGFloat = PostureRiseOrbKinematics.preferredLiveTravelDistance,
        cardInsets: NSEdgeInsets = NSEdgeInsets(
            top: WellnessReminderFloatingView.verticalInset,
            left: WellnessReminderFloatingView.horizontalInset,
            bottom: WellnessReminderFloatingView.verticalInset,
            right: WellnessReminderFloatingView.horizontalInset
        )
    ) -> CGFloat {
        guard kind == "posture", !reduceMotion else { return 0 }
        let bottomClearance = max(0, visualCardEdgeMargin - cardInsets.bottom)
        let availableBelow = max(0, settledFrame.minY - (visibleFrame.minY + bottomClearance))
        return floor(min(desiredTravelDistance, availableBelow))
    }

    /// Computes initial spring entrance offset from the nearest screen edge toward the target panel frame.
    public static func edgeEntranceVector(for frame: NSRect, in visibleFrame: NSRect) -> CGSize {
        let distTop = abs(visibleFrame.maxY - frame.maxY)
        let distBottom = abs(frame.minY - visibleFrame.minY)
        let distLeft = abs(frame.minX - visibleFrame.minX)
        let distRight = abs(visibleFrame.maxX - frame.maxX)
        let minEdge = min(min(distTop, distBottom), min(distLeft, distRight))

        if minEdge == distTop {
            return CGSize(width: 0, height: -34)
        } else if minEdge == distBottom {
            return CGSize(width: 0, height: 34)
        } else if minEdge == distRight {
            return CGSize(width: 42, height: 0)
        } else {
            return CGSize(width: -42, height: 0)
        }
    }

    public static func normalizedHorizontalSlider(_ raw: Double) -> Double {
        let span = 0.95 - 0.05
        return min(max((raw - 0.05) / span, 0.0), 1.0)
    }

    public static func normalizedVerticalSlider(_ raw: Double) -> Double {
        let span = 0.90 - 0.02
        return min(max((raw - 0.02) / span, 0.0), 1.0)
    }

    private static func frameInsets(for reminderAnimation: String) -> NSEdgeInsets {
        return NSEdgeInsets(
            top: WellnessReminderFloatingView.verticalInset,
            left: WellnessReminderFloatingView.horizontalInset,
            bottom: WellnessReminderFloatingView.verticalInset,
            right: WellnessReminderFloatingView.horizontalInset
        )
    }

    private static func panelSize(
        for contentView: NSView?,
        reminderAnimation: String,
        scale: Double = AppSettings.shared.wellnessPopupScale
    ) -> NSSize {
        let style = ReminderAnimationStyle.fromStoredValue(reminderAnimation) ?? .glassPill
        let metrics = WellnessPopupMetrics(scale: scale)
        let maxTargetWidth = WellnessReminderFloatingView.panelWidth(for: style, metrics: metrics)
        if let hosting = contentView {
            let fitting = hosting.fittingSize
            let targetWidth: CGFloat = (style == .glassPill && fitting.width > 40)
                ? min(maxTargetWidth, max(160, ceil(fitting.width)))
                : maxTargetWidth
            let targetHeight: CGFloat = max(72, ceil(fitting.height))
            if fitting.height > 20 {
                return NSSize(width: targetWidth, height: targetHeight)
            }
        }
        return NSSize(width: maxTargetWidth, height: 102)
    }

    private func showFloatingWindow() {
        guard let screen = Self.resolveTargetScreen() else { return }
        windowToken = UUID()

        let anim = AppSettings.shared.reminderAnimation
        let style = ReminderAnimationStyle.fromStoredValue(anim) ?? .glassPill
        let popupScale = AppSettings.shared.wellnessPopupScale
        let metrics = WellnessPopupMetrics(scale: popupScale)
        let insets = Self.frameInsets(for: anim)
        let activeKind = activeReminders.first?.kind ?? "blink"
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let baseOrbHeight = ceil(WellnessReminderFloatingView.verticalInset * 2 + metrics.orbDiameter * 1.44)
        let settledProbeHeight: CGFloat = (style == .glassOrb) ? max(84, baseOrbHeight) : 102
        let targetWidth = WellnessReminderFloatingView.panelWidth(for: style, metrics: metrics)
        let settledProbeFrame = Self.computeWindowFrame(
            visibleFrame: screen.visibleFrame,
            windowSize: NSSize(width: targetWidth, height: settledProbeHeight),
            horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
            verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
            cardInsets: insets
        )
        let orbTravel = (style == .glassOrb)
            ? Self.computeOrbTravelDistance(
                settledFrame: settledProbeFrame,
                visibleFrame: screen.visibleFrame,
                kind: activeKind,
                reduceMotion: reduceMotion,
                desiredTravelDistance: metrics.postureRiseTravelDistance,
                cardInsets: insets
            )
            : 0.0

        let contentView = WellnessReminderFloatingView(
            items: activeReminders,
            batchTotal: batchTotalCount,
            isPreview: isPreviewActive,
            isPositionPinned: isPreviewActive && isPositionPreviewPinned,
            entranceEdgeOffset: Self.edgeEntranceVector(
                for: settledProbeFrame,
                in: screen.visibleFrame
            ),
            orbTravelDistance: orbTravel,
            onComplete: { [weak self] item in
                self?.completeReminder(item)
            },
            onAutoDismiss: { [weak self] in
                let closeImmediately = (style == .glassOrb)
                self?.autoDismissCurrentReminder(immediateWindowClose: closeImmediately)
            },
            onDismissAll: { [weak self] in
                self?.dismissAll()
            },
            onPreferredHeightChange: { [weak self] height in
                self?.updatePreferredWindowHeight(height)
            }
        )

        let hostingView = PassthroughWellnessHostingView(rootView: contentView)
        hostingView.layoutSubtreeIfNeeded()
        let panelSize = Self.panelSize(for: hostingView, reminderAnimation: anim, scale: popupScale)
        let glassPillTravel = (style == .glassPill && !reduceMotion && !isPositionPreviewPinned)
            ? GlassPillGeometry(metrics: metrics).riseTravel
            : 0
        let targetFrame: NSRect
        if style == .glassOrb && orbTravel > 0 {
            let settledHeight = max(84, panelSize.height - orbTravel)
            let settledFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: NSSize(width: panelSize.width, height: settledHeight),
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            targetFrame = NSRect(
                x: settledFrame.origin.x,
                y: settledFrame.origin.y - orbTravel,
                width: panelSize.width,
                height: panelSize.height
            )
            hostingView.settledBandHeight = settledHeight + 16
        } else if style == .glassPill && glassPillTravel > 0 && panelSize.height > glassPillTravel + 40 {
            let settledHeight = max(84, panelSize.height - glassPillTravel)
            let settledFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: NSSize(width: panelSize.width, height: settledHeight),
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            targetFrame = NSRect(
                x: settledFrame.origin.x,
                y: settledFrame.origin.y - glassPillTravel,
                width: panelSize.width,
                height: panelSize.height
            )
            hostingView.settledBandHeight = settledHeight + 24
        } else {
            targetFrame = Self.computeWindowFrame(
                visibleFrame: screen.visibleFrame,
                windowSize: panelSize,
                horizontalPosition: Self.normalizedHorizontalSlider(AppSettings.shared.wellnessHorizontalPosition),
                verticalPosition: Self.normalizedVerticalSlider(AppSettings.shared.wellnessVerticalPosition),
                cardInsets: insets
            )
            hostingView.settledBandHeight = 0
        }
        updateBaseOriginIfNeeded(targetFrame.origin)

        if let win = reminderWindow {
            let preserveStackHeightDuringCollapse = (
                style == .glassPill
                    && !reduceMotion
                    && win.frame.height > targetFrame.height + 8
                    && !activeReminders.isEmpty
            )
            if let existingHost = win.contentView as? PassthroughWellnessHostingView<WellnessReminderFloatingView> {
                existingHost.rootView = contentView
                if !preserveStackHeightDuringCollapse {
                    existingHost.settledBandHeight = hostingView.settledBandHeight
                }
            } else {
                win.contentView = hostingView
            }
            if preserveStackHeightDuringCollapse {
                win.orderFrontRegardless()
                win.alphaValue = 1.0
                DispatchQueue.main.asyncAfter(deadline: .now() + GlassPillKinematics.stackCollapseSlideDuration + 0.06) { [weak self] in
                    guard let self, self.reminderWindow === win else { return }
                    self.updateWindowPosition(animated: false)
                }
            } else {
                win.setFrame(targetFrame, display: true, animate: false)
                win.orderFrontRegardless()
                win.alphaValue = 1.0
            }
            return
        }

        let window = WellnessReminderPanel(
            contentRect: targetFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isRestorable = false
        window.setFrameAutosaveName("")
        window.onScrollWheel = { [weak self] event in
            self?.handleTrackpadScroll(event: event)
        }

        // Position overlay at high shield-level to ensure 100% uninterrupted visibility over all apps
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 2)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.contentView = hostingView
        window.alphaValue = 1.0

        self.reminderWindow = window
        window.orderFrontRegardless()
    }

    private func updateBaseOriginIfNeeded(_ origin: NSPoint) {
        trackpadSwipeOffsetX = 0
        isSwipeDismissing = false
        baseWindowOrigin = origin
    }
}
