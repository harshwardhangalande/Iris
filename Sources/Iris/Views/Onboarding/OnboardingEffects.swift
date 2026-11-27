import SwiftUI

// MARK: - Staggered Blur-to-Sharp Line Reveal Modifier
struct OnboardingStaggerRevealModifier: ViewModifier {
    let appeared: Bool
    let order: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let delay = reduceMotion ? 0.0 : Double(order) * OnboardingMotionTokens.staggerInterval
        content
            .opacity(appeared ? 1.0 : 0.0)
            .offset(y: (appeared || reduceMotion) ? 0.0 : 10.0)
            .blur(radius: (appeared || reduceMotion) ? 0.0 : 3.0)
            .animation(
                OnboardingMotionTokens.transition(OnboardingMotionTokens.staggerReveal, reduceMotion: reduceMotion)
                    .delay(delay),
                value: appeared
            )
    }
}

public extension View {
    func onboardingStaggerReveal(appeared: Bool, order: Int, reduceMotion: Bool) -> some View {
        modifier(OnboardingStaggerRevealModifier(appeared: appeared, order: order, reduceMotion: reduceMotion))
    }
}

// MARK: - Organic Animated Eyelid Aperture Clip Shape
struct IrisEyelidApertureShape: Shape {
    /// 0.0 = closed line, 1.0 = open calm eye
    var openness: CGFloat

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let midY = rect.midY
        let clamped = max(0.02, min(1.12, openness))
        // Note: quadratic Bezier midpoint sits at 0.5 * control offset, so 0.84 gives ~42% vertical lift per lid.
        let halfLift = (rect.height * 0.84) * clamped

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY),
            control: CGPoint(x: rect.midX, y: midY - halfLift)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: midY),
            control: CGPoint(x: rect.midX, y: midY + halfLift)
        )
        path.closeSubpath()
        return path
    }
}
