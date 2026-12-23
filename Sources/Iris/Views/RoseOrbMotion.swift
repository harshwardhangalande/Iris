import Foundation

/// Layout within the floating panel. AppKit's positive Y points up, SwiftUI's points down.
/// The resting position is fixed even when the entrance needs extra room on one side.
struct RoseOrbMotion {
    static func usesSpaceAbove(_ kind: String) -> Bool {
        kind == "water" || kind == "breath"
    }

    static func travelFraction(_ kind: String) -> CGFloat {
        switch kind {
        case "posture": return 1
        case "water": return 0.75
        case "stretch", "breath": return 0.33
        default: return 0
        }
    }

    var width: CGFloat
    var height: CGFloat
    var iconY: CGFloat
    var tail: CGFloat = 0
    var emphasis: CGFloat = 0
    var impact: CGFloat = 0
    var reach: CGFloat = 0
    var lift: CGFloat = 0
    var bodyY: CGFloat { iconY + tail / 2 }

    /// Sample the existing orb clock. Complete every gesture before a long reminder parks.
    init(kind: String, state: PostureRiseOrbState, diameter d: CGFloat, travel: CGFloat, reduced: Bool) {
        let t = min(state.time, PostureRiseOrbKinematics.parkHoldTime)
        func progress(_ a: Double, _ b: Double) -> CGFloat {
            min(1, max(0, (t - a) / (b - a)))
        }
        func ease(_ a: Double, _ b: Double) -> CGFloat {
            let u = progress(a, b)
            return u * u * (3 - 2 * u)
        }
        func pulse(_ a: Double, _ b: Double) -> CGFloat {
            guard t > a, t < b else { return 0 }
            return sin(.pi * progress(a, b))
        }
        let size = state.discScale * d
        width = size
        height = size
        iconY = d * 0.72
        guard !reduced else {
            if kind == "stretch" { lift = 1 }
            return
        }
        switch kind {
        case "blink":
            emphasis = (1 - state.blinkState.openness) * ease(0.77, 0.80)
            width *= 1 + 0.055 * emphasis
            height *= 1 - 0.35 * emphasis
        case "water":
            let fall = progress(0.57, 1.185)
            let elongation = pulse(0.70, 1.185)
            impact = pulse(1.185, 1.54)
            iconY += travel * fall * fall + d * 0.06 * impact
            width *= 1 - 0.07 * elongation + 0.12 * impact
            height *= 1 + 0.18 * elongation - 0.17 * impact
            emphasis = 0.5 * elongation + impact
        case "posture":
            let remaining = t >= PostureRiseOrbKinematics.parkHoldTime ? 0 : 1 - state.orbYNormalized
            iconY += travel * remaining
            // At a display edge, shorten the glass tail to fit the available travel.
            tail = min(max(0, state.capsuleLengthFactor - state.capsuleWidthFactor) * d,
                       travel * (1 - remaining))
            if tail > 0 { width = d * state.capsuleWidthFactor }
            height = width + tail
            emphasis = tail / (1.32 * d)
        case "stretch":
            reach = ease(0.53, 1.12) * (1 - ease(1.27, 1.96))
            lift = ease(1.18, 1.92)
            iconY += travel * (1 - lift)
            width *= 1 + 0.46 * reach
            height *= 1 - 0.067 * reach + 0.12 * pulse(1.32, 1.93)
            emphasis = reach
        case "breath":
            emphasis = ease(0.36, 1.10) * (1 - ease(1.19, 2.05))
            iconY += travel * (1 - emphasis)
            width *= 1 + 0.16 * emphasis
            height = width
        default: break
        }
    }

    static func ripple(at t: TimeInterval, index: Int) -> CGFloat {
        min(1, max(0, (t - 1.185 - 0.16 * Double(index)) / 0.70))
    }
}
