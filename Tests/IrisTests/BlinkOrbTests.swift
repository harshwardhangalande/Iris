import Foundation
import SwiftUI
import Testing
@testable import Iris

@Suite("Blink Signature Glass Orb Choreography, Eye Morph & Palette Tests")
struct BlinkOrbTests {
    @Test("Shared skeleton grows dark disc from ~0.03s to 0.40s, pops orb with 8-11% overshoot, stays stationary, and pinches on exit")
    func sharedChoreographyAndStationaryOrb() {
        let sDot = PostureRiseOrbKinematics.state(at: 0.05, kind: "blink")
        #expect(sDot.discScale > 0.03 && sDot.discScale < 0.25)

        let sDisc = PostureRiseOrbKinematics.state(at: 0.40, kind: "blink")
        #expect(abs(sDisc.discScale - 1.16) < 0.02)

        let sPopStart = PostureRiseOrbKinematics.state(at: 0.50, kind: "blink")
        #expect(abs(sPopStart.orbScale - 0.60) < 0.03)
        #expect(sPopStart.blinkState.openness == 1.0)
        #expect(sPopStart.blinkState.arcBlend == 0.0)

        let sPopPeak = PostureRiseOrbKinematics.state(at: 0.67, kind: "blink")
        #expect(sPopPeak.orbScale > 1.08 && sPopPeak.orbScale < 1.13)

        let sSettled = PostureRiseOrbKinematics.state(at: 0.90, kind: "blink")
        #expect(abs(sSettled.orbScale - 1.0) < 0.02)
        #expect(sSettled.orbYNormalized == 1.0) // Stationary at destination throughout

        let sExitPinched = PostureRiseOrbKinematics.state(at: 2.27, kind: "blink")
        #expect(sExitPinched.orbScale == 0.0)
        #expect(sExitPinched.discScale > 1.10)

        let sEnd = PostureRiseOrbKinematics.state(at: 3.00, kind: "blink")
        #expect(sEnd.discScale == 0.0)
        #expect(sEnd.discOpacity == 0.0)
        #expect(sEnd.isFinished)
    }

    @Test("0.70s pop-peak squash compresses chevron height briefly before rebound at 0.73s")
    func popPeakOneFrameSquash() {
        let before = PostureRiseOrbKinematics.state(at: 0.65, kind: "blink").blinkState
        let squash = PostureRiseOrbKinematics.state(at: 0.70, kind: "blink").blinkState
        let rebound = PostureRiseOrbKinematics.state(at: 0.735, kind: "blink").blinkState
        let settled = PostureRiseOrbKinematics.state(at: 0.78, kind: "blink").blinkState

        #expect(before.openness == 1.0)
        #expect(squash.openness < 0.55)
        #expect(squash.squashScaleY < 0.82)
        #expect(squash.squashScaleX > 1.05)
        #expect(rebound.squashScaleY > 1.02)
        #expect(settled.openness == 1.0)
        #expect(abs(settled.squashScaleY - 1.0) < 0.01)
    }

    @Test("Double-blink sequence executes fast close, flat hold, and slower open across 0.80-1.07s and 1.07-1.33s")
    func doubleBlinkSequenceTimings() {
        // Blink 1 (0.80–1.07s)
        let b1OpenStart = BlinkOrbKinematics.sample(at: 0.79)
        let b1Closing = BlinkOrbKinematics.sample(at: 0.84)
        let b1Closed90 = BlinkOrbKinematics.sample(at: 0.90)
        let b1Closed97 = BlinkOrbKinematics.sample(at: 0.97)
        let b1Opening = BlinkOrbKinematics.sample(at: 1.00)
        let b1OpenEnd = BlinkOrbKinematics.sample(at: 1.07)

        #expect(b1OpenStart.openness == 1.0)
        #expect(b1Closing.openness < 0.65 && b1Closing.openness > 0.25)
        #expect(b1Closed90.openness == 0.0)
        #expect(b1Closed97.openness == 0.0)
        #expect(b1Opening.openness > 0.25 && b1Opening.openness < 0.85)
        #expect(b1OpenEnd.openness == 1.0)

        // Blink 2 (1.07–1.33s, sharper 0.06s close)
        let b2Closing = BlinkOrbKinematics.sample(at: 1.10)
        let b2Closed13 = BlinkOrbKinematics.sample(at: 1.13)
        let b2Closed20 = BlinkOrbKinematics.sample(at: 1.20)
        let b2Opening = BlinkOrbKinematics.sample(at: 1.27)
        let b2OpenEnd = BlinkOrbKinematics.sample(at: 1.33)

        #expect(b2Closing.openness < 0.60 && b2Closing.openness > 0.25)
        #expect(b2Closed13.openness == 0.0)
        #expect(b2Closed20.openness == 0.0)
        #expect(b2Opening.openness > 0.45 && b2Opening.openness < 0.90)
        #expect(b2OpenEnd.openness == 1.0)
    }

    @Test("1.35-1.47s cross-dissolve transitions from chevrons to happy arcs with 0.03d upward bob and holds cleanly")
    func crossDissolveIntoHappyArcs() {
        let preDissolve = BlinkOrbKinematics.sample(at: 1.34)
        let midDissolve = BlinkOrbKinematics.sample(at: 1.40)
        let bobPeak = BlinkOrbKinematics.sample(at: 1.425)
        let holdArc = BlinkOrbKinematics.sample(at: 1.60)
        let lateHold = BlinkOrbKinematics.sample(at: 2.20)

        #expect(preDissolve.arcBlend == 0.0)
        #expect(preDissolve.chevronOpacity == 1.0)
        #expect(midDissolve.arcBlend > 0.35 && midDissolve.arcBlend < 0.65)
        #expect(midDissolve.chevronOpacity > 0.15 && midDissolve.arcOpacity > 0.35)
        #expect(bobPeak.arcBobOffsetFactor < -0.025 && bobPeak.arcBobOffsetFactor >= -0.031)
        #expect(holdArc.arcBlend == 1.0)
        #expect(holdArc.arcBobOffsetFactor == 0.0)
        #expect(lateHold == .restingHappyArcs)
    }

    @Test("BlinkEyesShape supports AnimatablePair geometry across chevron, flat bar, and happy arc bounds")
    func blinkEyesShapeGeometry() {
        let d: CGFloat = 100.0
        let rect = CGRect(x: 0, y: 0, width: d, height: d)

        var shape = BlinkEyesShape(openness: 1.0, arcBlend: 0.0)
        let openChevron = shape.path(in: rect)
        #expect(!openChevron.isEmpty)
        #expect(openChevron.boundingRect.height > 12.0)

        shape.animatableData = AnimatablePair(0.0, 0.0)
        let flatBars = shape.path(in: rect)
        #expect(flatBars.boundingRect.height <= 0.1) // Two horizontal bars along y = d/2

        shape.animatableData = AnimatablePair(1.0, 1.0)
        let happyArcs = shape.path(in: rect)
        #expect(happyArcs.boundingRect.width > openChevron.boundingRect.width) // Happy arcs span wider (~0.29d vs ~0.20d each)

        shape.animatableData = AnimatablePair(0.5, 0.5)
        let midMorph = shape.path(in: rect)
        #expect(!midMorph.isEmpty)
    }

    @Test("Reference preset switches to Blink purple-pink-orange palette + dark indigo ink while Iris Theme remains default")
    func blinkReferenceVsIrisPalette() {
        let irisPal = OrbVisualPalette.resolve(
            preset: .irisTheme,
            colorTheme: .biophilicSage,
            kind: "blink",
            reduceTransparency: false,
            increaseContrast: false
        )
        let refBlinkPal = OrbVisualPalette.resolve(
            preset: .reference,
            colorTheme: .biophilicSage,
            kind: "blink",
            reduceTransparency: false,
            increaseContrast: false
        )
        let refPosturePal = OrbVisualPalette.resolve(
            preset: .reference,
            colorTheme: .biophilicSage,
            kind: "posture",
            reduceTransparency: false,
            increaseContrast: false
        )

        #expect(refBlinkPal.orbGradientStops != refPosturePal.orbGradientStops)
        #expect(refBlinkPal.iconInk != irisPal.iconInk)
    }

    @Test("Reduce Motion displays static happy arcs with fade-in/out only and no blink or overshoot")
    func reduceMotionHappyArcsOnly() {
        let mid = PostureRiseOrbKinematics.state(at: 0.85, kind: "blink", reduceMotion: true)
        #expect(mid.orbScale == 1.0)
        #expect(mid.orbOpacity == 1.0)
        #expect(mid.orbYNormalized == 1.0)
        #expect(mid.blinkState == .restingHappyArcs)

        let done = PostureRiseOrbKinematics.state(at: 3.00, kind: "blink", reduceMotion: true)
        #expect(done.isFinished)
        #expect(done.orbOpacity == 0.0)
    }
}
