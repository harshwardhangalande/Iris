import Foundation
import SwiftUI
import Testing
@testable import Iris

@Suite("Posture Rise Glass Orb Kinematics, Morph Shape & Integration Tests")
struct PostureRiseOrbTests {
    @Test("0.00-0.40s dark glass dot grows smoothly into settled disc")
    func darkDiscAppearPhase() {
        let s0 = PostureRiseOrbKinematics.state(at: 0.00, kind: "posture")
        #expect(s0.discScale == 0.0)
        #expect(s0.discOpacity == 0.0)

        let s10 = PostureRiseOrbKinematics.state(at: 0.10, kind: "posture")
        #expect(s10.discScale > 0.12 && s10.discScale < 0.45)
        #expect(s10.discOpacity > 0.20)

        let s40 = PostureRiseOrbKinematics.state(at: 0.40, kind: "posture")
        #expect(abs(s40.discScale - 1.16) < 0.02)
        #expect(s40.discOpacity == 1.0)
    }

    @Test("0.50-0.90s underdamped inner orb pops cleanly from ~0.6d to ~1.11d at 0.67s and settles at 1.0d")
    func underdampedOrbPop() {
        let s50 = PostureRiseOrbKinematics.state(at: 0.50, kind: "posture")
        #expect(abs(s50.orbScale - 0.60) < 0.03)
        #expect(s50.orbOpacity < 0.65)

        let s67 = PostureRiseOrbKinematics.state(at: 0.67, kind: "posture")
        #expect(abs(s67.orbScale - 1.113) < 0.025)
        #expect(abs(s67.orbOpacity - 1.0) < 0.01)

        let s90 = PostureRiseOrbKinematics.state(at: 0.90, kind: "posture")
        #expect(abs(s90.orbScale - 1.0) < 0.02)
        #expect(s90.orbYNormalized == 0.0)
    }

    @Test("0.90-2.10s critically damped rise hits ~50% at 1.15s, ~90% at 1.5s, settled at 2.0s; capsule peaks ~2.5d around 1.2s")
    func criticallyDampedRiseAndCapsuleTrail() {
        let s115 = PostureRiseOrbKinematics.state(at: 1.15, kind: "posture")
        #expect(abs(s115.orbYNormalized - 0.50) < 0.03)

        let s120 = PostureRiseOrbKinematics.state(at: 1.20, kind: "posture")
        #expect(abs(s120.capsuleLengthFactor - 2.50) < 0.05)
        #expect(abs(s120.capsuleWidthFactor - 1.20) < 0.03)

        let s150 = PostureRiseOrbKinematics.state(at: 1.50, kind: "posture")
        #expect(abs(s150.orbYNormalized - 0.91) < 0.03)
        #expect(abs(s150.iconMorphProgress - 1.0) < 0.01)

        let s200 = PostureRiseOrbKinematics.state(at: 2.00, kind: "posture")
        #expect(s200.orbYNormalized > 0.99)
        #expect(abs(s200.capsuleLengthFactor - 1.19) < 0.03)
        #expect(abs(s200.capsuleWidthFactor - 1.19) < 0.03)
    }

    @Test("0.95-1.50s chevron morphs cleanly through vertical bar (~1.17s) to full up arrow (~1.50s)")
    func iconMorphProgressAndShapeGeometry() {
        let sBefore = PostureRiseOrbKinematics.state(at: 0.90, kind: "posture")
        #expect(sBefore.iconMorphProgress == 0.0)

        let sBar = PostureRiseOrbKinematics.state(at: 1.17, kind: "posture")
        #expect(abs(sBar.iconMorphProgress - 0.42) < 0.02)

        let sArrow = PostureRiseOrbKinematics.state(at: 1.50, kind: "posture")
        #expect(abs(sArrow.iconMorphProgress - 1.0) < 0.01)

        let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
        let chevronPath = MorphablePostureArrowShape(morphProgress: 0.0).path(in: rect)
        let barPath = MorphablePostureArrowShape(morphProgress: 0.42).path(in: rect)
        let arrowPath = MorphablePostureArrowShape(morphProgress: 1.0).path(in: rect)

        #expect(!chevronPath.isEmpty)
        #expect(barPath.boundingRect.width < 1.0) // vertical collapsed bar around center X
        #expect(arrowPath.boundingRect.height > chevronPath.boundingRect.height)
    }

    @Test("2.20-3.00s closing sequence pinches orb in 0.07s, swells disc ~2.4s, and disappears by 3.0s")
    func pinchOutAndDiscFadeExit() {
        let sHold = PostureRiseOrbKinematics.state(at: 2.15, kind: "posture")
        #expect(abs(sHold.orbScale - 1.0) < 0.02)

        let sPinched = PostureRiseOrbKinematics.state(at: 2.27, kind: "posture")
        #expect(sPinched.orbScale == 0.0)
        #expect(sPinched.orbOpacity == 0.0)
        #expect(sPinched.discScale > 1.10)

        let sSwell = PostureRiseOrbKinematics.state(at: 2.40, kind: "posture")
        #expect(sSwell.discScale >= 1.22)

        let sEnd = PostureRiseOrbKinematics.state(at: 3.00, kind: "posture")
        #expect(sEnd.discScale == 0.0)
        #expect(sEnd.discOpacity == 0.0)
        #expect(sEnd.isFinished)
    }

    @Test("Other reminder kinds reuse appear/pop choreography without rising")
    func meaningMatchedNonPostureKinds() {
        for kind in ["blink", "water", "breath", "stretch"] {
            let popPeak = PostureRiseOrbKinematics.state(at: 0.67, kind: kind)
            let midRise = PostureRiseOrbKinematics.state(at: 1.20, kind: kind)
            #expect(abs(popPeak.orbScale - 1.113) < 0.025)
            #expect(midRise.orbYNormalized == 1.0)
            #expect(abs(midRise.capsuleLengthFactor - 1.19) < 0.03)
        }

        let waterStart = PostureRiseOrbKinematics.state(at: 0.90, kind: "water")
        let waterFilled = PostureRiseOrbKinematics.state(at: 1.65, kind: "water")
        #expect(waterFilled.waterFillLevel > waterStart.waterFillLevel + 0.5)
    }

    @Test("Reduce Motion disables rise, stretch, and morph while preserving final arrow")
    func reduceMotionCompliance() {
        let mid = PostureRiseOrbKinematics.state(at: 1.20, kind: "posture", reduceMotion: true)
        #expect(mid.orbYNormalized == 1.0)
        #expect(abs(mid.capsuleLengthFactor - 1.12) < 0.01)
        #expect(mid.iconMorphProgress == 1.0)
        #expect(mid.orbOpacity == 1.0)

        let done = PostureRiseOrbKinematics.state(at: 3.00, kind: "posture", reduceMotion: true)
        #expect(done.isFinished)
        #expect(done.orbOpacity == 0.0)
    }

    @Test("Live vertical travel distance stays strictly clamped inside visibleFrame")
    func verticalTravelClamping() {
        let visible = NSRect(x: 0, y: 0, width: 1440, height: 870)
        let topSettled = NSRect(x: 526, y: 760, width: 388, height: 92)
        let fullTravel = WellnessManager.computeOrbTravelDistance(
            settledFrame: topSettled,
            visibleFrame: visible,
            kind: "posture",
            reduceMotion: false
        )
        #expect(fullTravel == 140)

        let bottomSettled = NSRect(x: 526, y: 40, width: 388, height: 92)
        let clampedTravel = WellnessManager.computeOrbTravelDistance(
            settledFrame: bottomSettled,
            visibleFrame: visible,
            kind: "posture",
            reduceMotion: false
        )
        #expect(clampedTravel == 40)

        let blinkTravel = WellnessManager.computeOrbTravelDistance(
            settledFrame: topSettled,
            visibleFrame: visible,
            kind: "blink",
            reduceMotion: false
        )
        #expect(blinkTravel == 0)
    }

    @Test("One-shot live clock continues through 2.40s disc swell and auto-finishes cleanly at 3.00s unless paused by interaction")
    func oneShotClockAutoHidesLikeReference() {
        let clock = PostureRiseOrbClockController()
        let start = Date()
        clock.startEntrance(kind: "posture", reduceMotion: false, continuousOneShot: true)

        let tMidExit = clock.clockTime(at: start.addingTimeInterval(2.40), allowHaptics: false)
        #expect(abs(tMidExit - 2.40) < 0.01)

        let tEnd = clock.clockTime(at: start.addingTimeInterval(3.01), allowHaptics: false)
        #expect(tEnd == PostureRiseOrbKinematics.totalDuration)

        // Extended on-screen duration (e.g. 8s timeout) parks at 0% CPU after entrance until closing exit
        let extendedClock = PostureRiseOrbClockController()
        let extStart = Date()
        extendedClock.startEntrance(kind: "posture", reduceMotion: false, continuousOneShot: true, totalDuration: 8.0)
        let holdSample = extendedClock.clockTime(at: extStart.addingTimeInterval(4.5), allowHaptics: false)
        #expect(abs(holdSample - PostureRiseOrbKinematics.parkHoldTime) < 0.01)

        // Sub-storyboard 1s & 2s durations map cleanly into ending pinch & shrink cleanly
        let fastClock1s = PostureRiseOrbClockController()
        let start1s = Date()
        fastClock1s.startEntrance(kind: "posture", reduceMotion: false, continuousOneShot: true, totalDuration: 1.0)
        let exitStart1s = fastClock1s.clockTime(at: start1s.addingTimeInterval(0.55), allowHaptics: false)
        #expect(abs(exitStart1s - PostureRiseOrbKinematics.exitStartTime) < 0.03)
        let exitMid1s = fastClock1s.clockTime(at: start1s.addingTimeInterval(0.775), allowHaptics: false)
        #expect(abs(exitMid1s - 2.60) < 0.03)
        let end1s = fastClock1s.clockTime(at: start1s.addingTimeInterval(1.01), allowHaptics: false)
        #expect(end1s == PostureRiseOrbKinematics.totalDuration)

        let fastClock2s = PostureRiseOrbClockController()
        let start2s = Date()
        fastClock2s.startEntrance(kind: "posture", reduceMotion: false, continuousOneShot: true, totalDuration: 2.0)
        let exitStart2s = fastClock2s.clockTime(at: start2s.addingTimeInterval(1.35), allowHaptics: false)
        #expect(abs(exitStart2s - PostureRiseOrbKinematics.exitStartTime) < 0.03)
        let end2s = fastClock2s.clockTime(at: start2s.addingTimeInterval(2.01), allowHaptics: false)
        #expect(end2s == PostureRiseOrbKinematics.totalDuration)

        clock.pauseForExpansion()
        #expect(!clock.isTimelineActive)
    }
}
