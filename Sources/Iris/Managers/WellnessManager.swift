import Foundation
import Combine
import AppKit
import SwiftUI

final class WellnessReminderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var onScrollWheel: ((NSEvent) -> Void)?

    override func scrollWheel(with event: NSEvent) {
        onScrollWheel?(event)
    }
}

public final class WellnessManager: ObservableObject {
    public static let shared = WellnessManager()

    @Published public var activeMicroNotification: String?
    @Published public var activeReminders: [WellnessReminderItem] = []
    @Published public private(set) var isPreviewActive: Bool = false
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

    public func triggerAllRemindersPreview(character: MascotCharacter? = nil) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.triggerAllRemindersPreview(character: character)
            }
            return
        }
        let targetChar = character ?? AppSettings.shared.activeMascot
        let squadOn = (character == nil) && AppSettings.shared.squadModeEnabled
        let continuousMins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        isPreviewActive = true
        activeReminders.removeAll()

        let now = Date()
        let kindsAndIcons: [(kind: String, icon: String)] = [
            ("posture", "figure.walk"),
            ("water", "drop.fill"),
            ("blink", "eye.fill"),
            ("stretch", "figure.stand"),
            ("breath", "wind")
        ]
        let allItems: [WellnessReminderItem] = kindsAndIcons.map { entry in
            let itemChar = DialogueEngine.shared.resolvedPopupCharacter(
                forKind: entry.kind,
                homeCharacter: targetChar,
                squadEnabled: squadOn,
                date: now
            )
            let headline = ContextualCopyEngine.shared.wellnessHeadline(
                kind: entry.kind,
                character: itemChar,
                date: now,
                continuousWorkMinutes: continuousMins
            )
            return WellnessReminderItem(title: headline, icon: entry.icon, kind: entry.kind, character: itemChar)
        }

        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        batchTotalCount = allItems.count
        AudioPlayerService.shared.playPlayfulCelebration()
        HapticFeedbackService.shared.wellnessAlert()
        activeReminders = allItems
        activeMicroNotification = "All \(targetChar.name) popups"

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
        isPreviewActive = true
        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        batchTotalCount = 1
        activeReminders.removeAll()
        presentReminder(item: item)
    }

    public func triggerBlinkReminder(isPreview: Bool = false, character: MascotCharacter? = nil) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let ch = character ?? DialogueEngine.shared.resolvedPopupCharacter(
            forKind: "blink",
            homeCharacter: AppSettings.shared.activeMascot,
            squadEnabled: AppSettings.shared.squadModeEnabled
        )
        let mins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "blink", character: ch, continuousWorkMinutes: mins)
        let item = WellnessReminderItem(title: headline, icon: "eye.fill", kind: "blink", character: ch)
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerPostureReminder(isPreview: Bool = false, character: MascotCharacter? = nil) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let ch = character ?? DialogueEngine.shared.resolvedPopupCharacter(
            forKind: "posture",
            homeCharacter: AppSettings.shared.activeMascot,
            squadEnabled: AppSettings.shared.squadModeEnabled
        )
        let mins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "posture", character: ch, continuousWorkMinutes: mins)
        let item = WellnessReminderItem(title: headline, icon: "figure.walk", kind: "posture", character: ch)
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerWaterReminder(isPreview: Bool = false, character: MascotCharacter? = nil) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let ch = character ?? DialogueEngine.shared.resolvedPopupCharacter(
            forKind: "water",
            homeCharacter: AppSettings.shared.activeMascot,
            squadEnabled: AppSettings.shared.squadModeEnabled
        )
        let mins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "water", character: ch, continuousWorkMinutes: mins)
        let item = WellnessReminderItem(title: headline, icon: "drop.fill", kind: "water", character: ch)
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerStretchReminder(isPreview: Bool = false, character: MascotCharacter? = nil) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let ch = character ?? DialogueEngine.shared.resolvedPopupCharacter(
            forKind: "stretch",
            homeCharacter: AppSettings.shared.activeMascot,
            squadEnabled: AppSettings.shared.squadModeEnabled
        )
        let mins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "stretch", character: ch, continuousWorkMinutes: mins)
        let item = WellnessReminderItem(title: headline, icon: "figure.stand", kind: "stretch", character: ch)
        if isPreview { triggerSinglePreview(item) } else { presentReminder(item: item) }
    }

    public func triggerDeepBreathReminder(isPreview: Bool = false, character: MascotCharacter? = nil) {
        if !isPreview {
            guard TimerManager.shared.isWorkModeActive,
                  case .working = TimerManager.shared.state,
                  !MeetingDetector.shared.isMeetingOrRecordingActive else { return }
        }
        let ch = character ?? DialogueEngine.shared.resolvedPopupCharacter(
            forKind: "breath",
            homeCharacter: AppSettings.shared.activeMascot,
            squadEnabled: AppSettings.shared.squadModeEnabled
        )
        let mins = Int(StatsManager.shared.todayStats.continuousWorkSeconds / 60.0)
        let headline = ContextualCopyEngine.shared.wellnessHeadline(kind: "breath", character: ch, continuousWorkMinutes: mins)
        let item = WellnessReminderItem(title: headline, icon: "wind", kind: "breath", character: ch)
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

            // Strictly show one reminder pill at a time: queue additional live triggers sequentially
            if !activeReminders.isEmpty {
                pendingQueue.removeAll { $0.kind == item.kind }
                pendingQueue.append(item)
                return
            }
            batchTotalCount = 1
        }

        playReminderSound(for: item.kind)
        HapticFeedbackService.shared.wellnessAlert()
        activeReminders = [item]
        activeMicroNotification = item.title

        showFloatingWindow()

        // Auto-dismiss safety timer (if sequential items exist in queue, finish and show next one by one)
        let isOrb = AppSettings.shared.reminderAnimation == "orb"
        let dismissDuration: TimeInterval = isPreviewActive ? 60.0 : (isOrb ? 8.0 : 18.0)

        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: dismissDuration, repeats: false) { [weak self] _ in
            self?.finishCurrentAndAdvanceQueue()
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

    public func completeTinyWin(_ item: WellnessReminderItem) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.completeTinyWin(item)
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
            finishCurrentAndAdvanceQueue()
        } else {
            showFloatingWindow()
        }
    }

    public func autoDismissCurrentReminder() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.autoDismissCurrentReminder()
            }
            return
        }
        finishCurrentAndAdvanceQueue()
    }

    private func finishCurrentAndAdvanceQueue() {
        let nextQueued = pendingQueue.isEmpty ? nil : pendingQueue.removeFirst()
        dismissWindowOnly()
        if let next = nextQueued {
            let work = DispatchWorkItem { [weak self] in
                self?.presentReminder(item: next)
            }
            queueWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: work)
        }
    }

    public func dismissAll() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.dismissAll()
            }
            return
        }
        pendingQueue.removeAll()
        queueWorkItem?.cancel()
        queueWorkItem = nil
        batchTotalCount = 1
        dismissWindowOnly()
    }

    private func dismissWindowOnly() {
        activeReminders.removeAll()
        activeMicroNotification = nil
        isPreviewActive = false
        dismissTimer?.invalidate()

        trackpadSnapBackWork?.cancel()
        trackpadSnapBackWork = nil
        trackpadSwipeOffsetX = 0
        isSwipeDismissing = false
        baseWindowOrigin = nil

        guard let win = reminderWindow else { return }
        self.reminderWindow = nil
        win.ignoresMouseEvents = true

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.25
            win.animator().alphaValue = 0.0
        }, completionHandler: {
            win.orderOut(nil)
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

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            win.animator().setFrameOrigin(NSPoint(x: flyX, y: startOrigin.y))
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            win.orderOut(nil)
            guard self?.windowToken == activeToken else { return }
            self?.trackpadSwipeOffsetX = 0
            self?.isSwipeDismissing = false
            self?.baseWindowOrigin = nil
        })
    }

    public func togglePreview() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.togglePreview()
            }
            return
        }
        if isPreviewActive && reminderWindow != nil {
            dismissAll()
        } else {
            isPreviewActive = true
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
        guard let win = reminderWindow, let screen = win.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let settings = AppSettings.shared
        let isOrb = settings.reminderAnimation == "orb"
        let windowWidth: CGFloat = isOrb ? 340 : 456
        let windowHeight: CGFloat = isOrb ? 300 : 220

        let targetFrame = computeWindowFrame(screen: screen, windowWidth: windowWidth, height: windowHeight)
        updateBaseOriginIfNeeded(targetFrame.origin)
        win.setFrame(targetFrame, display: true, animate: animated)

        if isPreviewActive {
            dismissTimer?.invalidate()
            dismissTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: false) { [weak self] _ in
                self?.dismissAll()
            }
        }
    }

    private func computeWindowFrame(screen: NSScreen, windowWidth: CGFloat, height windowHeight: CGFloat) -> NSRect {
        let settings = AppSettings.shared
        return Self.computeWindowFrame(
            visibleFrame: screen.visibleFrame,
            windowWidth: windowWidth,
            height: windowHeight,
            horizontalPosition: settings.wellnessHorizontalPosition,
            verticalPosition: settings.wellnessVerticalPosition
        )
    }

    public static func computeWindowFrame(
        visibleFrame: NSRect,
        windowWidth: CGFloat,
        height windowHeight: CGFloat,
        horizontalPosition: Double,
        verticalPosition: Double
    ) -> NSRect {
        // Keep the full pill + outer glow halo strictly inside the display's safe visible bounds
        let safeRect = visibleFrame.insetBy(dx: 8, dy: 8)
        let clampedW = min(windowWidth, safeRect.width)
        let clampedH = min(windowHeight, safeRect.height)
        let availableWidth = max(0, safeRect.width - clampedW)
        let availableHeight = max(0, safeRect.height - clampedH)

        let rawX = safeRect.origin.x + (availableWidth * CGFloat(horizontalPosition))
        let topOffsetRatio = CGFloat(verticalPosition)
        let rawY = safeRect.origin.y + (availableHeight * (1.0 - topOffsetRatio))

        let x = min(max(rawX, safeRect.minX), max(safeRect.minX, safeRect.maxX - clampedW))
        let y = min(max(rawY, safeRect.minY), max(safeRect.minY, safeRect.maxY - clampedH))

        return NSRect(x: x, y: y, width: clampedW, height: clampedH)
    }

    private func showFloatingWindow() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        windowToken = UUID()

        let contentView = WellnessReminderFloatingView(
            items: activeReminders,
            batchTotal: batchTotalCount,
            isPreview: isPreviewActive,
            onComplete: { [weak self] item in
                self?.completeReminder(item)
            },
            onAutoDismiss: { [weak self] in
                self?.autoDismissCurrentReminder()
            },
            onDismissAll: { [weak self] in
                self?.dismissAll()
            }
        )

        let hostingView = NSHostingView(rootView: contentView)
        let settings = AppSettings.shared
        let isOrb = settings.reminderAnimation == "orb"
        let windowWidth: CGFloat = isOrb ? 340 : 456
        let windowHeight: CGFloat = isOrb ? 300 : 220

        let targetFrame = computeWindowFrame(screen: screen, windowWidth: windowWidth, height: windowHeight)
        updateBaseOriginIfNeeded(targetFrame.origin)

        if let win = reminderWindow {
            win.contentView = hostingView
            win.setFrame(targetFrame, display: true, animate: true)
            win.orderFrontRegardless()
            win.alphaValue = 1.0
            return
        }

        let window = WellnessReminderPanel(
            contentRect: targetFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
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
