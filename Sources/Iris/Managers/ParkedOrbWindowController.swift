import AppKit
import SwiftUI

// MARK: - Parked Orb Data Model & Eviction Rules

public struct ParkedOrbEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let item: WellnessReminderItem
    public let parkedAt: Date
    public let expiresAt: Date
    public let isPreview: Bool

    public init(
        id: UUID = UUID(),
        item: WellnessReminderItem,
        parkedAt: Date = Date(),
        expiresAt: Date,
        isPreview: Bool
    ) {
        self.id = id
        self.item = item
        self.parkedAt = parkedAt
        self.expiresAt = expiresAt
        self.isPreview = isPreview
    }
}

// MARK: - Single Static Parked Orb View (Zero TimelineView / 0% Idle CPU)

public struct ParkedOrbMiniBadgeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var envReduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared

    let item: WellnessReminderItem
    let geometry: GlassPillGeometry
    let preset: OrbColorPreset
    let colorTheme: IrisColorTheme
    let isHovered: Bool

    public init(
        item: WellnessReminderItem,
        geometry: GlassPillGeometry,
        preset: OrbColorPreset,
        colorTheme: IrisColorTheme,
        isHovered: Bool = false
    ) {
        self.item = item
        self.geometry = geometry
        self.preset = preset
        self.colorTheme = colorTheme
        self.isHovered = isHovered
    }

    private var reduceTransparency: Bool {
        envReduceTransparency || glassManager.systemReduceTransparency
    }

    private var increaseContrast: Bool {
        (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
    }

    public var body: some View {
        let d = geometry.parkedOrbDiameter
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: colorTheme,
            kind: item.kind,
            colorScheme: colorScheme,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        let symbolName = WellnessPopupCategorySpec.forKind(item.kind).actionSymbol

        ZStack {
            if !reduceTransparency {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: d * 0.5, alpha: 1.0)
                    .clipShape(Circle())
            }

            Circle()
                .fill(palette.pillBodyColor)

            if !reduceTransparency {
                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: palette.innerGlowSecondaryColor.opacity(isHovered ? 0.95 : 0.72), location: 0.0),
                                .init(color: palette.innerGlowColor, location: 0.45),
                                .init(color: .clear, location: 1.0)
                            ],
                            center: UnitPoint(x: 0.5, y: 0.65),
                            startRadius: 1,
                            endRadius: d * 0.65
                        )
                    )
            }

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [palette.topSpecularRimColor, .clear, palette.lowerLavenderRimColor],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: increaseContrast ? 1.4 : 0.9
                )

            Image(systemName: symbolName)
                .font(.system(size: geometry.parkedOrbIconWidth, weight: .semibold))
                .foregroundColor(palette.textInk)
                .shadow(color: palette.innerGlowSecondaryColor.opacity(0.8), radius: 2.5, x: 0, y: 0)
        }
        .frame(width: d, height: d)
        .scaleEffect(isHovered ? 1.12 : 1.0)
        .shadow(color: Color.black.opacity(palette.usesDarkGlassSurface ? 0.42 : 0.16), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Top-Center Dock Overlay & 0.60s Flight Window Controller

public final class ParkedOrbWindowController: ObservableObject {
    public static let shared = ParkedOrbWindowController()

    @Published public private(set) var entries: [ParkedOrbEntry] = []

    private var dockWindow: NSPanel?
    private var flightWindow: NSPanel?
    private var expiryTimer: Timer?
    private var activeFlightWork: DispatchWorkItem?
    private weak var targetScreen: NSScreen?

    private init() {}

    deinit {
        expiryTimer?.invalidate()
        activeFlightWork?.cancel()
    }

    /// Pure deterministic queue insertion: preserves oldest-first order (updates duplicate kind in place; evicts oldest past `maxCount`).
    public static func enqueueParkedEntry(
        item: WellnessReminderItem,
        isPreview: Bool,
        now: Date = Date(),
        maxCount: Int = GlassPillKinematics.maxParkedOrbs,
        lifetime: TimeInterval = GlassPillKinematics.parkedOrbLifetime,
        into list: inout [ParkedOrbEntry]
    ) {
        if let existingIndex = list.firstIndex(where: { $0.item.kind == item.kind }) {
            let previous = list[existingIndex]
            list[existingIndex] = ParkedOrbEntry(
                id: previous.id,
                item: item,
                parkedAt: previous.parkedAt,
                expiresAt: now.addingTimeInterval(max(1.0, lifetime)),
                isPreview: isPreview
            )
            return
        }
        while list.count >= max(1, maxCount) {
            list.removeFirst()
        }
        list.append(
            ParkedOrbEntry(
                item: item,
                parkedAt: now,
                expiresAt: now.addingTimeInterval(max(1.0, lifetime)),
                isPreview: isPreview
            )
        )
    }

    public static func dockFrame(
        forScreenVisible visibleFrame: NSRect,
        orbCount: Int,
        geometry: GlassPillGeometry
    ) -> NSRect {
        let count = max(1, orbCount)
        let d = geometry.parkedOrbDiameter
        let spacing = max(5.0, geometry.h * 0.18)
        let width = CGFloat(count) * d + CGFloat(max(0, count - 1)) * spacing + 28
        let height = d + 20
        let x = visibleFrame.midX - (width * 0.5)
        // Strictly clear of menu bar and hardware notch (`visibleFrame.maxY` already sits below menu bar/notch)
        let y = visibleFrame.maxY - 12 - height
        return NSRect(x: round(x), y: round(y), width: round(width), height: round(height))
    }

    public func flyAndPark(
        item: WellnessReminderItem,
        fromScreenPoint: CGPoint?,
        screen: NSScreen?,
        metrics: WellnessPopupMetrics,
        isPreview: Bool,
        reduceMotion: Bool
    ) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.flyAndPark(
                    item: item,
                    fromScreenPoint: fromScreenPoint,
                    screen: screen,
                    metrics: metrics,
                    isPreview: isPreview,
                    reduceMotion: reduceMotion
                )
            }
            return
        }

        let resolvedScreen = screen ?? WellnessManager.resolveTargetScreen()
        guard let target = resolvedScreen else { return }
        targetScreen = target

        let geom = GlassPillGeometry(metrics: metrics)
        let dockRect = Self.dockFrame(forScreenVisible: target.visibleFrame, orbCount: min(GlassPillKinematics.maxParkedOrbs, entries.count + 1), geometry: geom)
        let destPoint = CGPoint(x: dockRect.midX, y: dockRect.midY)

        if reduceMotion || fromScreenPoint == nil {
            parkNow(item: item, isPreview: isPreview, metrics: metrics, screen: target)
            return
        }

        let startPoint = fromScreenPoint!
        activeFlightWork?.cancel()
        closeFlightWindow()

        let frame = target.frame
        let panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true

        let localStart = CGPoint(x: startPoint.x - frame.minX, y: frame.height - (startPoint.y - frame.minY))
        let localEnd = CGPoint(x: destPoint.x - frame.minX, y: frame.height - (destPoint.y - frame.minY))
        let flightView = ParkedOrbFlightOverlayView(
            item: item,
            geometry: geom,
            preset: AppSettings.shared.orbColorPreset,
            colorTheme: AppSettings.shared.colorTheme,
            localStartPoint: localStart,
            localEndPoint: localEnd,
            startedAt: Date()
        )
        panel.contentView = NSHostingView(rootView: flightView)
        panel.orderFrontRegardless()
        self.flightWindow = panel

        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.closeFlightWindow()
            self.parkNow(item: item, isPreview: isPreview, metrics: metrics, screen: target)
        }
        activeFlightWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + GlassPillTimingConfig.standard.parkedExitDuration, execute: work)
    }

    private func parkNow(
        item: WellnessReminderItem,
        isPreview: Bool,
        metrics: WellnessPopupMetrics,
        screen: NSScreen
    ) {
        Self.enqueueParkedEntry(item: item, isPreview: isPreview, into: &entries)
        updateDockWindow(metrics: metrics, screen: screen)
        rescheduleExpiryTimer()
    }

    public func reopen(_ entry: ParkedOrbEntry) {
        removeEntry(id: entry.id)
        WellnessManager.shared.presentReminder(item: entry.item)
    }

    public func completeDirectly(_ entry: ParkedOrbEntry) {
        removeEntry(id: entry.id)
        HapticFeedbackService.shared.buttonTap()
        AudioPlayerService.shared.playTinyWinChime(step: min(5, StatsManager.shared.completedPillarsToday.count + 1))
        if !entry.isPreview {
            StatsManager.shared.recordWellnessCompleted(kind: entry.item.kind)
        }
    }

    public func dismissEntry(_ entry: ParkedOrbEntry) {
        removeEntry(id: entry.id)
    }

    public func clearPreviewOrbs() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in self?.clearPreviewOrbs() }
            return
        }
        entries.removeAll { $0.isPreview }
        if entries.isEmpty {
            activeFlightWork?.cancel()
            activeFlightWork = nil
            closeFlightWindow()
            closeDockWindow()
        } else if let screen = targetScreen ?? WellnessManager.resolveTargetScreen() {
            updateDockWindow(metrics: WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale), screen: screen)
        }
        rescheduleExpiryTimer()
    }

    public func dismissAll() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in self?.dismissAll() }
            return
        }
        activeFlightWork?.cancel()
        activeFlightWork = nil
        entries.removeAll()
        expiryTimer?.invalidate()
        expiryTimer = nil
        closeFlightWindow()
        closeDockWindow()
    }

    private func removeEntry(id: UUID) {
        entries.removeAll { $0.id == id }
        if entries.isEmpty {
            expiryTimer?.invalidate()
            expiryTimer = nil
            closeDockWindow()
        } else if let screen = targetScreen ?? WellnessManager.resolveTargetScreen() {
            updateDockWindow(metrics: WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale), screen: screen)
            rescheduleExpiryTimer()
        }
    }

    private func updateDockWindow(metrics: WellnessPopupMetrics, screen: NSScreen) {
        guard !entries.isEmpty else {
            closeDockWindow()
            return
        }
        let geom = GlassPillGeometry(metrics: metrics)
        let rect = Self.dockFrame(forScreenVisible: screen.visibleFrame, orbCount: entries.count, geometry: geom)
        let view = ParkedOrbDockHostView(
            controller: self,
            geometry: geom
        )
        if let panel = dockWindow {
            panel.setFrame(rect, display: true, animate: false)
            if let host = panel.contentView as? NSHostingView<ParkedOrbDockHostView> {
                host.rootView = view
            } else {
                panel.contentView = NSHostingView(rootView: view)
            }
            panel.orderFrontRegardless()
            return
        }

        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) - 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.contentView = NSHostingView(rootView: view)
        panel.orderFrontRegardless()
        self.dockWindow = panel
    }

    private func rescheduleExpiryTimer() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        guard let earliest = entries.map(\.expiresAt).min() else { return }
        let interval = max(0.5, earliest.timeIntervalSinceNow)
        expiryTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            guard let self else { return }
            let now = Date()
            self.entries.removeAll { $0.expiresAt <= now }
            if self.entries.isEmpty {
                self.closeDockWindow()
            } else if let screen = self.targetScreen ?? WellnessManager.resolveTargetScreen() {
                self.updateDockWindow(metrics: WellnessPopupMetrics(scale: AppSettings.shared.wellnessPopupScale), screen: screen)
                self.rescheduleExpiryTimer()
            }
        }
    }

    private func closeDockWindow() {
        dockWindow?.orderOut(nil)
        dockWindow?.contentView = nil
        dockWindow = nil
    }

    private func closeFlightWindow() {
        flightWindow?.orderOut(nil)
        flightWindow?.contentView = nil
        flightWindow = nil
    }
}

// MARK: - Transient 0.60s Flight Renderer (Runs Strictly During Active 0.60s Transfer)

private struct ParkedOrbFlightOverlayView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var envReduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @Namespace private var ns

    let item: WellnessReminderItem
    let geometry: GlassPillGeometry
    let preset: OrbColorPreset
    let colorTheme: IrisColorTheme
    let localStartPoint: CGPoint
    let localEndPoint: CGPoint
    let startedAt: Date

    var body: some View {
        let fullSize = geometry.pillSize(for: item.title)
        let fullW = fullSize.width
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: colorTheme,
            kind: item.kind,
            colorScheme: colorScheme,
            reduceTransparency: envReduceTransparency || glassManager.systemReduceTransparency,
            increaseContrast: (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
        )

        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(startedAt))
                let state = GlassPillKinematics.frameState(
                    phase: .parkedExiting(startedAt: startedAt),
                    elapsed: elapsed,
                    config: .standard,
                    isHovered: false,
                    isPressed: false,
                    reduceMotion: false
                )
                let point = GlassPillKinematics.parkedFlightPoint(
                    from: localStartPoint,
                    to: localEndPoint,
                    progress: state.parkedFlightProgress
                )

                let reduceTrans = envReduceTransparency || glassManager.systemReduceTransparency
                let incContrast = (colorSchemeContrast == .increased) || glassManager.systemIncreaseContrast
                GlassPillSurfaceView(
                    item: item,
                    frameState: state,
                    geometry: geometry,
                    palette: palette,
                    fullPillWidth: fullW,
                    fullPillHeight: fullSize.height,
                    riseTravelDistance: 0,
                    holdToConfirm: false,
                    holdProgress: 0,
                    isConfirmPressed: false,
                    isConfirmHovered: false,
                    reduceMotion: false,
                    reduceTransparency: reduceTrans,
                    increaseContrast: incContrast,
                    usesNativeGlass: {
                        if #available(macOS 26.0, *) { return !reduceTrans }
                        return false
                    }(),
                    glassNamespace: ns,
                    stepBadge: nil,
                    onPillTap: {},
                    onCheckTap: {},
                    onCheckPressChanged: { _ in }
                )
                .position(point)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - Top-Center Dock View (Static Orbs with Hover, Click-to-Reopen & Context Actions)

private final class ParkedOrbDockHoverState: ObservableObject {
    @Published var hoveredId: UUID? = nil
}

private struct ParkedOrbDockHostView: View {
    @ObservedObject var controller: ParkedOrbWindowController
    @ObservedObject var settings = AppSettings.shared
    @StateObject private var hoverState = ParkedOrbDockHoverState()

    let geometry: GlassPillGeometry

    var body: some View {
        let spacing = max(5.0, geometry.h * 0.18)
        HStack(spacing: spacing) {
            ForEach(controller.entries) { entry in
                let isHovered = (hoverState.hoveredId == entry.id)
                Button(action: {
                    if NSEvent.modifierFlags.contains(.option) {
                        controller.completeDirectly(entry)
                    } else {
                        controller.reopen(entry)
                    }
                }) {
                    ParkedOrbMiniBadgeView(
                        item: entry.item,
                        geometry: geometry,
                        preset: settings.orbColorPreset,
                        colorTheme: settings.colorTheme,
                        isHovered: isHovered
                    )
                }
                .buttonStyle(.plain)
                .help("\(entry.item.title) — Click to reopen or Option-click to complete")
                .onHover { inside in
                    withAnimation(.spring(response: 0.20, dampingFraction: 0.72)) {
                        hoverState.hoveredId = inside ? entry.id : (hoverState.hoveredId == entry.id ? nil : hoverState.hoveredId)
                    }
                }
                .contextMenu {
                    Button("Open Reminder") { controller.reopen(entry) }
                    Button("Complete Now") { controller.completeDirectly(entry) }
                    Divider()
                    Button("Dismiss") { controller.dismissEntry(entry) }
                }
                .accessibilityLabel("Parked reminder: \(entry.item.title)")
                .accessibilityHint("Activate to reopen reminder")
                .accessibilityAction(named: Text("Complete reminder")) {
                    controller.completeDirectly(entry)
                }
                .accessibilityAction(named: Text("Dismiss reminder")) {
                    controller.dismissEntry(entry)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
