import SwiftUI
import AppKit

// MARK: - Canonical 2-Style Reminder Architecture & Legacy Migration
public enum ReminderAnimationStyle: String, CaseIterable, Identifiable, Equatable, Sendable {
    case glassPill = "glassPill"
    case glassOrb = "glassOrb"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .glassPill: return "Glass Pill"
        case .glassOrb: return "Glass Orb"
        }
    }

    public var subtitle: String {
        switch self {
        case .glassPill: return "Smoky droplet pill & auto-stack"
        case .glassOrb: return "Tiny blinking droplet that expands"
        }
    }

    public static func fromStoredValue(_ raw: String?) -> ReminderAnimationStyle? {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !normalized.isEmpty else {
            return nil
        }
        switch normalized {
        case "glasspill", "glass_pill", "glass-pill", "held", "combined",
             "glasscard", "glass_card", "glass-card", "mascotcard", "mascot_card", "mascot-card",
             "auto", "playful", "pill":
            return .glassPill
        case "glassorb", "glass_orb", "glass-orb", "orb":
            return .glassOrb
        default:
            return nil
        }
    }
}

public struct ReminderStyleMigration: Equatable, Sendable {
    public let style: ReminderAnimationStyle
    public let holdToConfirmEnabled: Bool
    public let shouldPersistMigration: Bool

    public static func migrate(
        rawValue: String?,
        hasStoredKey: Bool,
        alreadyMigrated: Bool,
        currentHoldToConfirm: Bool
    ) -> ReminderStyleMigration {
        // Fresh installs default to Glass Pill with Hold-to-confirm off.
        guard hasStoredKey else {
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        }

        let normalized = rawValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""

        if alreadyMigrated {
            let parsed = ReminderAnimationStyle.fromStoredValue(normalized)
            let resolved = parsed ?? .glassPill
            return ReminderStyleMigration(
                style: resolved,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: parsed == nil || resolved.rawValue.lowercased() != normalized
            )
        }

        switch normalized {
        case "auto", "playful", "pill", "mascotcard", "glasscard":
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        case "orb", "glassorb":
            return ReminderStyleMigration(
                style: .glassOrb,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        case "held":
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: true,
                shouldPersistMigration: true
            )
        case "combined", "glasspill":
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        default:
            return ReminderStyleMigration(
                style: .glassPill,
                holdToConfirmEnabled: currentHoldToConfirm,
                shouldPersistMigration: true
            )
        }
    }
}

// MARK: - Continuous Popup Size Metrics & Legacy 3-Stop Presets (Scale 0.75...2.00 Across Pill & Orb)
public struct WellnessPopupMetrics: Equatable, Sendable {
    public static let minScale: Double = 0.75
    public static let maxScale: Double = 2.00
    public static let defaultScale: Double = 1.00

    public static let minDuration: TimeInterval = 1.0
    public static let maxDuration: TimeInterval = 30.0
    public static let defaultDuration: TimeInterval = 6.0

    public let scaleFactor: CGFloat
    public let pillMaxWidth: CGFloat
    public let pillHeight: CGFloat
    public let pillIconCircleSize: CGFloat
    public let pillPaddingH: CGFloat
    public let pillPaddingV: CGFloat
    public let confirmButtonDiameter: CGFloat
    public let stackShadowPillWidth: CGFloat
    public let orbDiameter: CGFloat
    public let postureRiseTravelDistance: CGFloat

    public init(scale rawScale: Double) {
        let clamped = CGFloat(min(max(rawScale.isFinite ? rawScale : Self.defaultScale, Self.minScale), Self.maxScale))
        self.scaleFactor = clamped

        self.pillMaxWidth = round(420 * clamped)
        self.pillHeight = round(52 * clamped)
        self.pillIconCircleSize = round(26 * clamped)
        self.pillPaddingH = max(10, round(13 * clamped))
        self.pillPaddingV = max(6, round(9 * clamped))
        self.confirmButtonDiameter = max(28, round(52 * clamped))
        self.stackShadowPillWidth = round(360 * clamped)
        self.orbDiameter = round(34 * clamped)
        self.postureRiseTravelDistance = round(min(220.0, max(96.0, 140.0 * clamped)))
    }
}

public enum WellnessPopupSize: String, CaseIterable, Identifiable, Equatable, Sendable {
    case small = "small"
    case medium = "medium"
    case large = "large"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    public var descriptionText: String {
        let m = metrics
        return "\(title) (\(Int(round(m.pillHeight)))pt pill · \(Int(round(m.orbDiameter)))pt orb)"
    }

    public var scaleFactor: CGFloat {
        switch self {
        case .small: return 44.0 / 52.0
        case .medium: return 1.00
        case .large: return 64.0 / 52.0
        }
    }

    public var metrics: WellnessPopupMetrics {
        WellnessPopupMetrics(scale: Double(scaleFactor))
    }

    public static func nearest(toScale scale: Double) -> WellnessPopupSize {
        if scale < 0.93 { return .small }
        if scale > 1.15 { return .large }
        return .medium
    }

    public var pillMaxWidth: CGFloat { metrics.pillMaxWidth }
    public var pillHeight: CGFloat { metrics.pillHeight }
    public var pillIconCircleSize: CGFloat { metrics.pillIconCircleSize }
    public var pillPaddingH: CGFloat { metrics.pillPaddingH }
    public var pillPaddingV: CGFloat { metrics.pillPaddingV }
    public var confirmButtonDiameter: CGFloat { metrics.confirmButtonDiameter }
    public var stackShadowPillWidth: CGFloat { metrics.stackShadowPillWidth }
    public var orbDiameter: CGFloat { metrics.orbDiameter }
    public var postureRiseTravelDistance: CGFloat { metrics.postureRiseTravelDistance }
}

// MARK: - Contrast-Safe RGBA Color Pair (Testable Without UI Window Host)
public struct RGBAColorSpec: Equatable, Sendable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    public var relativeLuminance: Double {
        func linearize(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    public func contrastRatio(against other: RGBAColorSpec) -> Double {
        let l1 = relativeLuminance
        let l2 = other.relativeLuminance
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}

// MARK: - Text Balance Helper (Prevents Awkward Short Orphan Last Words)
public enum WellnessPopupTextLayout {
    public static func balanceTrailingOrphan(_ text: String) -> String {
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count >= 3,
              let last = words.last,
              last.count <= 6,
              words[words.count - 2].count <= 9 else {
            return text
        }
        let head = words.dropLast(2).joined(separator: " ")
        let tail = "\(words[words.count - 2])\u{00A0}\(last)"
        return head.isEmpty ? tail : "\(head) \(tail)"
    }
}

// MARK: - Per-Reminder Category Metadata & Context Icons (macOS 13 Safe SF Symbols)
public struct WellnessPopupCategorySpec: Equatable, Sendable {
    public let kind: String
    public let categoryLabel: String
    public let actionSymbol: String
    public let actionVerb: String
    public let accessibilityHint: String

    public static func forKind(_ kind: String) -> WellnessPopupCategorySpec {
        switch kind {
        case "water":
            return WellnessPopupCategorySpec(
                kind: "water",
                categoryLabel: "HYDRATION",
                actionSymbol: "drop.fill",
                actionVerb: "Sip",
                accessibilityHint: "Log a quick hydration sip"
            )
        case "blink":
            return WellnessPopupCategorySpec(
                kind: "blink",
                categoryLabel: "EYE BLINK",
                actionSymbol: "eye.fill",
                actionVerb: "Blink",
                accessibilityHint: "Confirm gentle eye blinks"
            )
        case "posture":
            return WellnessPopupCategorySpec(
                kind: "posture",
                categoryLabel: "POSTURE",
                actionSymbol: "figure.walk",
                actionVerb: "Sit Up",
                accessibilityHint: "Confirm relaxed upright posture"
            )
        case "stretch":
            return WellnessPopupCategorySpec(
                kind: "stretch",
                categoryLabel: "STRETCH",
                actionSymbol: "figure.arms.open",
                actionVerb: "Stretch",
                accessibilityHint: "Confirm quick desk stretch"
            )
        case "breath":
            return WellnessPopupCategorySpec(
                kind: "breath",
                categoryLabel: "BREATH",
                actionSymbol: "wind",
                actionVerb: "Exhale",
                accessibilityHint: "Confirm slow deep exhale"
            )
        default:
            return WellnessPopupCategorySpec(
                kind: kind,
                categoryLabel: "WELLNESS",
                actionSymbol: "checkmark.circle.fill",
                actionVerb: "Done",
                accessibilityHint: "Complete reminder"
            )
        }
    }
}

// MARK: - Top-Center Continuous Rounded Rect Perimeter Shape for Rim Countdown
/// Traces clockwise from top-center around a continuous rounded rectangle so `.trim(from: 0, to: p)`
/// animates cleanly along the rim without starting mid-edge at 3 o'clock.
public struct TopCenterRoundedRectPerimeter: Shape {
    public var cornerRadius: CGFloat

    public init(cornerRadius: CGFloat) {
        self.cornerRadius = cornerRadius
    }

    public func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, min(rect.width, rect.height) / 2.0)
        var p = Path()
        guard rect.width > 0, rect.height > 0 else { return p }

        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        p.closeSubpath()
        return p
    }
}

// MARK: - Single-Owner Hover-Pausable Countdown Controller
/// Drives the rim countdown line cleanly only while visible and unpaused.
/// Guaranteed zero timer/CPU activity when paused by hover or once dismissed.
public final class WellnessCountdownController: ObservableObject {
    @Published public private(set) var remainingFraction: Double = 1.0
    @Published public private(set) var isPaused: Bool = false

    private var totalDuration: TimeInterval = 0
    private var remainingTime: TimeInterval = 0
    private var lastTickTime: Date?
    private var tickTimer: Timer?
    private var onExpire: (() -> Void)?
    private var hasCompleted: Bool = false

    public init() {}

    deinit {
        stop()
    }

    public func start(duration: TimeInterval, initialPause: Bool = false, onExpire: @escaping () -> Void) {
        stop()
        guard duration > 0 else {
            remainingFraction = 0
            return
        }
        self.totalDuration = duration
        self.remainingTime = duration
        self.remainingFraction = 1.0
        self.onExpire = onExpire
        self.hasCompleted = false
        self.isPaused = initialPause
        if !initialPause {
            scheduleTickTimer()
        }
    }

    public func setPaused(_ paused: Bool) {
        guard totalDuration > 0, !hasCompleted, isPaused != paused else { return }
        if paused {
            flushElapsedTime()
            tickTimer?.invalidate()
            tickTimer = nil
            isPaused = true
        } else {
            isPaused = false
            scheduleTickTimer()
        }
    }

    /// Deterministic test & simulation step helper.
    public func advance(by elapsed: TimeInterval) {
        guard totalDuration > 0, !hasCompleted, !isPaused, elapsed > 0 else { return }
        remainingTime = max(0, remainingTime - elapsed)
        remainingFraction = max(0, min(1, remainingTime / totalDuration))
        if remainingTime <= 0 {
            completeCountdown()
        }
    }

    public func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        lastTickTime = nil
        onExpire = nil
    }

    private func scheduleTickTimer() {
        tickTimer?.invalidate()
        lastTickTime = Date()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.flushElapsedTime()
        }
    }

    private func flushElapsedTime() {
        guard !isPaused, !hasCompleted, totalDuration > 0 else { return }
        let now = Date()
        let dt = max(0, now.timeIntervalSince(lastTickTime ?? now))
        lastTickTime = now
        remainingTime = max(0, remainingTime - dt)
        remainingFraction = max(0, min(1, remainingTime / totalDuration))
        if remainingTime <= 0 {
            completeCountdown()
        }
    }

    private func completeCountdown() {
        guard !hasCompleted else { return }
        hasCompleted = true
        let callback = onExpire
        stop()
        callback?()
    }
}
