import Foundation

enum BreakApproach: String, CaseIterable {
    case edge, menuBar, capsule, adaptive

    var title: String {
        switch self {
        case .edge: return "Ultra-thin edge"
        case .menuBar: return "Menu bar"
        case .capsule: return "Floating capsule"
        case .adaptive: return "Adaptive Flight Path"
        }
    }

    var detail: String {
        switch self {
        case .edge: return "A paper crane follows the bottom edge and fades as your pointer approaches."
        case .menuBar: return "The crane travels inside the Iris menu bar item. The workspace stays clear."
        case .capsule: return "A glass capsule near the top folds down to a crane, then opens for the final countdown."
        case .adaptive: return "A fine trail fades near the pointer. A countdown follows it for the last 10 seconds."
        }
    }
}

/// A reading of the work timer. Drawing never writes back to the schedule.
struct FlightReading: Equatable {
    let remaining: TimeInterval
    let duration: TimeInterval

    static func live(enabled: Bool, state: AppState, remaining: TimeInterval, lead: Int) -> Self? {
        guard enabled, state == .working, remaining > 0, remaining <= Double(lead) else { return nil }
        return Self(remaining: remaining, duration: Double(lead))
    }

    var progress: CGFloat { min(1, max(0, 1 - remaining / duration)) }
    var seconds: Int { max(1, Int(ceil(remaining))) }
    var showsCursor: Bool { remaining <= 10 }
    var expanded: Bool { duration - remaining < 4 || showsCursor }
    var announcement: String { "Break in \(seconds) \(seconds == 1 ? "second" : "seconds")" }

    // Interpolate at most one tick. If the work clock stalls, the art waits too.
    func interpolated(by delta: TimeInterval) -> Self {
        Self(remaining: max(0.001, remaining - min(0.999, max(0, delta))), duration: duration)
    }

    /// AppKit screen coordinates use the lower left as the origin. The visible
    /// work area can start well above it or be narrower when the Dock is on a side.
    static func edgeFrame(display: CGRect) -> CGRect {
        CGRect(x: display.minX, y: display.minY, width: display.width,
               height: IrisDesign.Approach.edgeHeight)
    }

    static func cursorOrigin(pointer: CGPoint, size: CGSize, bounds: CGRect) -> CGPoint {
        let gap = IrisDesign.Space.regular
        let x = pointer.x + gap + size.width <= bounds.maxX
            ? pointer.x + gap : pointer.x - size.width - gap
        let below = pointer.y - size.height - gap
        let y = below >= bounds.minY + IrisDesign.Space.roomy ? below : pointer.y + gap
        return CGPoint(x: max(bounds.minX, min(x, bounds.maxX - size.width)),
                       y: max(bounds.minY + IrisDesign.Space.roomy, min(y, bounds.maxY - size.height)))
    }
}
