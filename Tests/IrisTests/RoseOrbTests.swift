import Foundation
import Testing
@testable import Iris

@Suite("Rose Glass motion")
struct RoseOrbTests {
    private let kinds = ["blink", "water", "posture", "stretch", "breath"]

    private func sample(_ kind: String, _ time: Double, reduced: Bool = false) -> RoseOrbMotion {
        let frame = PostureRiseOrbKinematics.state(at: time, kind: kind, reduceMotion: reduced)
        let distance = reduced ? 0 : RoseOrbMotion.travelFraction(kind) * 140
        return RoseOrbMotion(kind: kind, state: frame, diameter: 34, travel: distance, reduced: reduced)
    }

    @Test func signatures() {
        for t in [0.92, 1.17] {
            let blink = sample("blink", t)
            #expect(blink.height < blink.width * 0.7)
        }
        #expect(sample("blink", 1.07).height > sample("blink", 0.92).height)
        #expect(sample("water", 0.55).iconY < sample("water", 1.18).iconY)
        #expect(sample("water", 1.35).width > sample("water", 1.35).height)
        #expect(RoseOrbMotion.ripple(at: 1.3, index: 0) > 0)
        #expect(RoseOrbMotion.ripple(at: 1.3, index: 1) == 0)
        #expect(sample("posture", 1.2).tail > 30)
        #expect(sample("posture", 0.8).iconY > sample("posture", 1.9).iconY)
        #expect(sample("stretch", 1.12).width > sample("stretch", 1.12).height * 1.4)
        #expect(sample("stretch", 1.12).iconY > sample("stretch", 1.96).iconY)
        #expect(sample("breath", 1.16).iconY < sample("breath", 0.5).iconY)
        #expect(sample("breath", 1.16).width > sample("breath", 2.05).width)
    }

    @Test func stationaryBeforeParkingAndOnReducedMotion() {
        for kind in kinds {
            let parked = sample(kind, PostureRiseOrbKinematics.parkHoldTime)
            let end = sample(kind, PostureRiseOrbKinematics.exitStartTime)
            #expect(parked.iconY == end.iconY)
            #expect(parked.width == end.width && parked.height == end.height)
            #expect(parked.tail == 0 && parked.emphasis == 0)
            for t in [0.2, 0.93, 1.22, 1.8, 2.6] {
                let still = sample(kind, t, reduced: true)
                #expect(still.height == still.width && still.width == 34 * 1.12)
                #expect(still.bodyY == 34 * 0.72 && still.emphasis == 0)
            }
        }
    }

    @Test func edgeLimits() {
        let screen = CGRect(x: -1280, y: -200, width: 1280, height: 800)
        for kind in kinds {
            let above = RoseOrbMotion.usesSpaceAbove(kind)
            let dock = CGRect(x: -900, y: above ? 500 : -200, width: 360, height: 100)
            let center = CGRect(x: -900, y: 120, width: 360, height: 100)
            #expect(WellnessManager.computeOrbTravelDistance(settledFrame: dock, visibleFrame: screen,
                                                             kind: kind, reduceMotion: false) == 0)
            #expect(WellnessManager.computeOrbTravelDistance(settledFrame: center, visibleFrame: screen,
                                                             kind: kind, reduceMotion: true) == 0)
            let full = WellnessManager.computeOrbTravelDistance(settledFrame: center, visibleFrame: screen,
                                                               kind: kind, reduceMotion: false)
            #expect(full == floor(140 * RoseOrbMotion.travelFraction(kind)))
            for d: CGFloat in [26, 34, 68] {
                for travel: CGFloat in [0, 1, full] {
                    for step in 0...180 {
                        let state = PostureRiseOrbKinematics.state(at: Double(step)/60, kind: kind)
                        let pose = RoseOrbMotion(kind: kind, state: state, diameter: d, travel: travel, reduced: false)
                        let within = pose.bodyY >= pose.height / 2 &&
                            pose.bodyY + pose.height / 2 <= 1.44 * d + travel && pose.width <= 1.92 * d
                        if !within {
                            Issue.record("Clipped \(kind), frame \(step), diameter \(d), travel \(travel)")
                            break
                        }
                    }
                }
            }
        }
    }
}
