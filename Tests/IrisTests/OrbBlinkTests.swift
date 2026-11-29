import Foundation
import Testing
@testable import Iris

@Suite("Orb Code-Drawn Eye Blink & Glance Kinematics Tests")
struct OrbBlinkTests {
    @Test("Double-blink closes smoothly around 0.1s, opens around 0.15s, double-blinks, and rests")
    func doubleBlinkTimingCadence() {
        let initialOpen = OrbBlinkKinematics.sample(elapsedSeconds: 0.0)
        #expect(abs(initialOpen.openness - 1.0) < 0.001)

        // Mid-first close (~0.095s)
        let firstClosed = OrbBlinkKinematics.sample(elapsedSeconds: 0.095)
        #expect(firstClosed.openness < 0.25)

        // End of first open (~0.25s)
        let firstOpened = OrbBlinkKinematics.sample(elapsedSeconds: 0.25)
        #expect(abs(firstOpened.openness - 1.0) < 0.01)

        // Mid-second close (~0.465s)
        let secondClosed = OrbBlinkKinematics.sample(elapsedSeconds: 0.465)
        #expect(secondClosed.openness < 0.25)

        // Rest period (~1.0s)
        let resting = OrbBlinkKinematics.sample(elapsedSeconds: 1.0)
        #expect(abs(resting.openness - 1.0) < 0.001)
        #expect(abs(resting.glanceOffsetX) < 0.001)
    }

    @Test("Alternate cycles perform a gentle horizontal glance while keeping eyes open")
    func occasionalGentleGlance() {
        let cycle1Rest = OrbBlinkKinematics.sample(elapsedSeconds: OrbBlinkKinematics.cycleDuration + 1.70)
        #expect(abs(cycle1Rest.openness - 1.0) < 0.001)
        #expect(cycle1Rest.glanceOffsetX > 0.5)

        let cycle3Rest = OrbBlinkKinematics.sample(elapsedSeconds: (OrbBlinkKinematics.cycleDuration * 3.0) + 1.70)
        #expect(abs(cycle3Rest.openness - 1.0) < 0.001)
        #expect(cycle3Rest.glanceOffsetX < -0.5)
    }
}
