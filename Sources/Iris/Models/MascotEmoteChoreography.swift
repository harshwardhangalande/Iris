import SwiftUI

/// Defines a single articulated keyframe step in a mascot popup emote sequence.
public struct EmoteKeyframe {
    public let delay: TimeInterval
    public let duration: TimeInterval
    public let damping: Double
    public let apply: (MascotViewModel, CGFloat) -> Void

    public init(
        at delay: TimeInterval,
        duration: TimeInterval = 0.34,
        damping: Double = 0.68,
        _ apply: @escaping (MascotViewModel, CGFloat) -> Void
    ) {
        self.delay = delay
        self.duration = duration
        self.damping = damping
        self.apply = apply
    }
}

public struct EmoteSequence {
    public let loopDuration: TimeInterval
    public let keyframes: [EmoteKeyframe]
}

/// Central choreography catalog mapping every (MascotCharacter, popup kind) pair to a unique expressive animation.
public enum MascotEmoteCatalog {

    public static func sequence(character: MascotCharacter, kind: String) -> EmoteSequence {
        switch (character, kind) {
        // =====================================================================
        // OLLIE (20/20 Owl)
        // =====================================================================
        case (.ollie, "stretch"):
            // Left wing up -> down, right wing up -> down, neck/head turn left -> right -> center
            return EmoteSequence(loopDuration: 4.1, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.34, damping: 0.60) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbAngle = 132
                    vm.leftLimbOffsetY = -0.22
                    vm.bodyTiltAngle = 6
                    vm.headTiltAngle = 5
                },
                EmoteKeyframe(at: 0.65, duration: 0.30, damping: 0.72) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.bodyTiltAngle = 0
                    vm.headTiltAngle = 0
                },
                EmoteKeyframe(at: 1.05, duration: 0.34, damping: 0.60) { vm, _ in
                    vm.rightLimbAngle = -132
                    vm.rightLimbOffsetY = -0.22
                    vm.bodyTiltAngle = -6
                    vm.headTiltAngle = -5
                },
                EmoteKeyframe(at: 1.55, duration: 0.32, damping: 0.72) { vm, _ in
                    vm.rightLimbAngle = 0
                    vm.rightLimbOffsetY = 0
                    vm.bodyTiltAngle = 0
                    vm.headTiltAngle = 0
                },
                EmoteKeyframe(at: 1.98, duration: 0.38, damping: 0.68) { vm, size in
                    vm.headYawOffset = -0.10
                    vm.headTiltAngle = -11
                    vm.pupilOffset = CGSize(width: -size * 0.06, height: 0)
                },
                EmoteKeyframe(at: 2.55, duration: 0.42, damping: 0.68) { vm, size in
                    vm.headYawOffset = 0.10
                    vm.headTiltAngle = 11
                    vm.pupilOffset = CGSize(width: size * 0.06, height: 0)
                },
                EmoteKeyframe(at: 3.15, duration: 0.30, damping: 0.56) { vm, _ in
                    vm.headYawOffset = 0
                    vm.headTiltAngle = 0
                    vm.pupilOffset = .zero
                    vm.bounceOffset = -4
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 3.48, duration: 0.28, damping: 0.75) { vm, _ in
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.ollie, "posture"):
            // Brief forward slouch followed by snapping upright tall with alert ear-tuft & align sparkles
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.40, damping: 0.75) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 1.06, height: 0.91)
                    vm.bounceOffset = 4
                    vm.headTiltAngle = -8
                    vm.headYawOffset = -0.04
                },
                EmoteKeyframe(at: 0.85, duration: 0.34, damping: 0.55) { vm, _ in
                    vm.bodyScale = CGSize(width: 0.95, height: 1.08)
                    vm.bounceOffset = -5
                    vm.headTiltAngle = 0
                    vm.headYawOffset = 0
                    vm.leftLimbAngle = 16
                    vm.rightLimbAngle = -16
                    vm.propSparkOpacity = 1.0
                    vm.propSparkOffsetY = -0.08
                },
                EmoteKeyframe(at: 1.40, duration: 0.35, damping: 0.74) { vm, _ in
                    vm.bodyScale = CGSize(width: 0.98, height: 1.04)
                    vm.bounceOffset = -2
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                },
                EmoteKeyframe(at: 2.50, duration: 0.40, damping: 0.80) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                    vm.propSparkOffsetY = 0
                }
            ])

        case (.ollie, "water"):
            // Floating cyan drop glides toward beak -> tips head back to gulp -> delighted wing flap
            return EmoteSequence(loopDuration: 3.5, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.30, damping: 0.70) { vm, size in
                    vm.resetPose(animated: false)
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.46
                    vm.propWaterScale = 0.9
                    vm.pupilOffset = CGSize(width: 0, height: -size * 0.04)
                },
                EmoteKeyframe(at: 0.55, duration: 0.42, damping: 0.72) { vm, size in
                    vm.propWaterDropY = -0.10
                    vm.propWaterScale = 1.05
                    vm.headTiltAngle = -15
                    vm.pupilOffset = CGSize(width: 0, height: -size * 0.06)
                },
                EmoteKeyframe(at: 1.10, duration: 0.25, damping: 0.50) { vm, _ in
                    vm.propWaterOpacity = 0.0
                    vm.headTiltAngle = 4
                    vm.pupilOffset = .zero
                    vm.leftLimbAngle = 62
                    vm.rightLimbAngle = -62
                    vm.bounceOffset = -5
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.50, duration: 0.28, damping: 0.65) { vm, _ in
                    vm.leftLimbAngle = 15
                    vm.rightLimbAngle = -15
                    vm.bounceOffset = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.headTiltAngle = 0
                },
                EmoteKeyframe(at: 1.85, duration: 0.24, damping: 0.55) { vm, _ in
                    vm.leftLimbAngle = 55
                    vm.rightLimbAngle = -55
                    vm.bounceOffset = -3
                },
                EmoteKeyframe(at: 2.25, duration: 0.35, damping: 0.78) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.ollie, "blink"):
            // Slow deliberate 20/20 owl blinks + left/right distance eye scan
            return EmoteSequence(loopDuration: 3.4, keyframes: [
                EmoteKeyframe(at: 0.10, duration: 0.16, damping: 0.85) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.bodyScale = CGSize(width: 1.02, height: 0.97)
                },
                EmoteKeyframe(at: 0.42, duration: 0.18, damping: 0.72) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.bodyScale = CGSize(width: 1, height: 1)
                },
                EmoteKeyframe(at: 0.85, duration: 0.32, damping: 0.74) { vm, size in
                    vm.pupilOffset = CGSize(width: -size * 0.07, height: -size * 0.02)
                    vm.headTiltAngle = -5
                },
                EmoteKeyframe(at: 1.40, duration: 0.36, damping: 0.74) { vm, size in
                    vm.pupilOffset = CGSize(width: size * 0.07, height: -size * 0.02)
                    vm.headTiltAngle = 5
                },
                EmoteKeyframe(at: 1.95, duration: 0.16, damping: 0.85) { vm, _ in
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.headTiltAngle = 0
                    vm.pupilOffset = .zero
                },
                EmoteKeyframe(at: 2.25, duration: 0.18, damping: 0.75) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        case (.ollie, "breath"):
            // Slow fluffy owl belly inhale (wings gently expand) -> calm soothing exhale halo
            return EmoteSequence(loopDuration: 4.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.75, damping: 0.90) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 1.10, height: 1.08)
                    vm.bounceOffset = -4
                    vm.leftLimbAngle = 24
                    vm.rightLimbAngle = -24
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.85
                    vm.propBreathScale = 1.25
                },
                EmoteKeyframe(at: 2.15, duration: 1.85, damping: 0.92) { vm, _ in
                    vm.bodyScale = CGSize(width: 0.96, height: 0.95)
                    vm.bounceOffset = 2
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.65
                },
                EmoteKeyframe(at: 4.05, duration: 0.30, damping: 0.80) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        // =====================================================================
        // PIP (Tree Frog)
        // =====================================================================
        case (.pip, "stretch"):
            // Frog crouch -> energetic upward leap stretch -> bouncy jelly landing wobble
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.28, damping: 0.75) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 1.14, height: 0.82)
                    vm.bounceOffset = 6
                    vm.leftLimbAngle = -14
                    vm.rightLimbAngle = 14
                },
                EmoteKeyframe(at: 0.42, duration: 0.36, damping: 0.56) { vm, _ in
                    vm.bodyScale = CGSize(width: 0.88, height: 1.15)
                    vm.bounceOffset = -14
                    vm.leftLimbAngle = 22
                    vm.rightLimbAngle = -22
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 0.88, duration: 0.28, damping: 0.50) { vm, _ in
                    vm.bodyScale = CGSize(width: 1.10, height: 0.88)
                    vm.bounceOffset = 3
                    vm.bodyTiltAngle = -7
                },
                EmoteKeyframe(at: 1.25, duration: 0.30, damping: 0.55) { vm, _ in
                    vm.bodyScale = CGSize(width: 0.96, height: 1.04)
                    vm.bounceOffset = 0
                    vm.bodyTiltAngle = 6
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                },
                EmoteKeyframe(at: 1.65, duration: 0.32, damping: 0.72) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bodyTiltAngle = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.pip, "posture"):
            // Wobbly lilypad balance left/right -> snaps cleanly tall and poised at center
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.35, damping: 0.70) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyTiltAngle = -13
                    vm.bodyOffset = CGSize(width: -4, height: 2)
                    vm.bodyScale = CGSize(width: 1.04, height: 0.95)
                },
                EmoteKeyframe(at: 0.50, duration: 0.40, damping: 0.68) { vm, _ in
                    vm.bodyTiltAngle = 11
                    vm.bodyOffset = CGSize(width: 4, height: 1)
                },
                EmoteKeyframe(at: 1.00, duration: 0.34, damping: 0.55) { vm, _ in
                    vm.bodyTiltAngle = 0
                    vm.bodyOffset = .zero
                    vm.bodyScale = CGSize(width: 0.95, height: 1.07)
                    vm.bounceOffset = -4
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.30, duration: 0.38, damping: 0.78) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.pip, "water"):
            // Looks up at descending dewdrop -> happy bounce catch + splash ring
            return EmoteSequence(loopDuration: 3.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.25, damping: 0.75) { vm, size in
                    vm.resetPose(animated: false)
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.50
                    vm.propWaterScale = 1.0
                    vm.pupilOffset = CGSize(width: 0, height: -size * 0.06)
                },
                EmoteKeyframe(at: 0.50, duration: 0.42, damping: 0.70) { vm, _ in
                    vm.propWaterDropY = -0.02
                    vm.headTiltAngle = -10
                    vm.bodyScale = CGSize(width: 1.05, height: 0.94)
                },
                EmoteKeyframe(at: 0.96, duration: 0.26, damping: 0.48) { vm, _ in
                    vm.propWaterOpacity = 0.0
                    vm.headTiltAngle = 0
                    vm.bodyScale = CGSize(width: 0.94, height: 1.08)
                    vm.bounceOffset = -7
                    vm.pupilOffset = .zero
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.45, duration: 0.34, damping: 0.70) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                },
                EmoteKeyframe(at: 2.20, duration: 0.30, damping: 0.78) { vm, _ in
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.pip, "blink"):
            // True amphibian eye-retract blink: left eye dips & closes, then right, then both together
            return EmoteSequence(loopDuration: 3.3, keyframes: [
                EmoteKeyframe(at: 0.10, duration: 0.16, damping: 0.70) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.isLeftEyeClosed = true
                    vm.eyeSquishY = 0.04
                },
                EmoteKeyframe(at: 0.38, duration: 0.18, damping: 0.70) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.eyeSquishY = 0
                },
                EmoteKeyframe(at: 0.75, duration: 0.16, damping: 0.70) { vm, _ in
                    vm.isRightEyeClosed = true
                    vm.eyeSquishY = 0.04
                },
                EmoteKeyframe(at: 1.03, duration: 0.18, damping: 0.70) { vm, _ in
                    vm.isRightEyeClosed = false
                    vm.eyeSquishY = 0
                },
                EmoteKeyframe(at: 1.50, duration: 0.18, damping: 0.75) { vm, _ in
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.eyeSquishY = 0.055
                    vm.bodyScale = CGSize(width: 1.03, height: 0.96)
                },
                EmoteKeyframe(at: 1.90, duration: 0.22, damping: 0.65) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.eyeSquishY = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                }
            ])

        case (.pip, "breath"):
            // Frog throat/belly vocal-sac balloon inflation + peaceful exhale
            return EmoteSequence(loopDuration: 4.3, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.70, damping: 0.88) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bellyPulseScale = 1.24
                    vm.bodyScale = CGSize(width: 1.08, height: 1.05)
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.85
                    vm.propBreathScale = 1.22
                },
                EmoteKeyframe(at: 2.10, duration: 1.80, damping: 0.92) { vm, _ in
                    vm.bellyPulseScale = 1.0
                    vm.bodyScale = CGSize(width: 0.97, height: 0.96)
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.60
                },
                EmoteKeyframe(at: 4.00, duration: 0.25, damping: 0.80) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        // =====================================================================
        // KOA (Zen Koala)
        // =====================================================================
        case (.koa, "stretch"):
            // Alternating fluffy ear lift left/right + gentle side lean shoulder stretch
            return EmoteSequence(loopDuration: 3.9, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.36, damping: 0.62) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbAngle = 28
                    vm.leftLimbOffsetY = -0.08
                    vm.bodyTiltAngle = -9
                    vm.headTiltAngle = -6
                },
                EmoteKeyframe(at: 0.65, duration: 0.34, damping: 0.70) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.bodyTiltAngle = 0
                    vm.headTiltAngle = 0
                },
                EmoteKeyframe(at: 1.05, duration: 0.36, damping: 0.62) { vm, _ in
                    vm.rightLimbAngle = -28
                    vm.rightLimbOffsetY = -0.08
                    vm.bodyTiltAngle = 9
                    vm.headTiltAngle = 6
                },
                EmoteKeyframe(at: 1.65, duration: 0.34, damping: 0.70) { vm, _ in
                    vm.rightLimbAngle = 0
                    vm.rightLimbOffsetY = 0
                    vm.bodyTiltAngle = 0
                    vm.headTiltAngle = 0
                },
                EmoteKeyframe(at: 2.10, duration: 0.36, damping: 0.58) { vm, _ in
                    vm.leftLimbAngle = 22
                    vm.rightLimbAngle = -22
                    vm.bodyScale = CGSize(width: 0.96, height: 1.07)
                    vm.bounceOffset = -4
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.75, duration: 0.38, damping: 0.75) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.koa, "posture"):
            // Drowsy slump -> bamboo-tall serene alignment rise
            return EmoteSequence(loopDuration: 3.8, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.42, damping: 0.78) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 1.06, height: 0.91)
                    vm.bounceOffset = 4
                    vm.headTiltAngle = 9
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                },
                EmoteKeyframe(at: 0.85, duration: 0.36, damping: 0.58) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.headTiltAngle = 0
                    vm.bodyScale = CGSize(width: 0.95, height: 1.08)
                    vm.bounceOffset = -5
                    vm.leftLimbAngle = 14
                    vm.rightLimbAngle = -14
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.30, duration: 0.40, damping: 0.78) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.koa, "water"):
            // Warm zen sip: dips nose smoothly to floating droplet, leans back with cozy closed-eye smile
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.35, damping: 0.75) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.35
                },
                EmoteKeyframe(at: 0.55, duration: 0.42, damping: 0.75) { vm, _ in
                    vm.propWaterDropY = -0.05
                    vm.headTiltAngle = 10
                    vm.bounceOffset = 2
                },
                EmoteKeyframe(at: 1.15, duration: 0.38, damping: 0.65) { vm, _ in
                    vm.propWaterOpacity = 0.0
                    vm.headTiltAngle = -7
                    vm.bounceOffset = -3
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.leftLimbAngle = 14
                    vm.rightLimbAngle = -14
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.15, duration: 0.40, damping: 0.78) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.bounceOffset = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.koa, "blink"):
            // Peaceful Zen wink left -> wink right -> slow calm double blink
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.10, duration: 0.20, damping: 0.80) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.isLeftEyeClosed = true
                    vm.leftLimbAngle = 10
                },
                EmoteKeyframe(at: 0.50, duration: 0.20, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.leftLimbAngle = 0
                },
                EmoteKeyframe(at: 0.90, duration: 0.20, damping: 0.80) { vm, _ in
                    vm.isRightEyeClosed = true
                    vm.rightLimbAngle = -10
                },
                EmoteKeyframe(at: 1.30, duration: 0.20, damping: 0.80) { vm, _ in
                    vm.isRightEyeClosed = false
                    vm.rightLimbAngle = 0
                },
                EmoteKeyframe(at: 1.80, duration: 0.24, damping: 0.85) { vm, _ in
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                },
                EmoteKeyframe(at: 2.35, duration: 0.24, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        case (.koa, "breath"):
            // Floating eucalyptus levitation meditate breath
            return EmoteSequence(loopDuration: 4.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.80, damping: 0.92) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bounceOffset = -7
                    vm.bodyScale = CGSize(width: 1.07, height: 1.07)
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.leftLimbAngle = 12
                    vm.rightLimbAngle = -12
                    vm.propBreathOpacity = 0.85
                    vm.propBreathScale = 1.26
                },
                EmoteKeyframe(at: 2.15, duration: 1.85, damping: 0.92) { vm, _ in
                    vm.bounceOffset = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.65
                },
                EmoteKeyframe(at: 4.05, duration: 0.25, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        // =====================================================================
        // BARNABY (Curious Bunny)
        // =====================================================================
        case (.barnaby, "stretch"):
            // Left ear salute up -> right ear salute up -> cheerful bunny hop & twist
            return EmoteSequence(loopDuration: 3.8, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.28, damping: 0.56) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbAngle = 18
                    vm.leftLimbOffsetY = -0.09
                    vm.headTiltAngle = -6
                },
                EmoteKeyframe(at: 0.45, duration: 0.26, damping: 0.65) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbAngle = -18
                    vm.rightLimbOffsetY = -0.09
                    vm.headTiltAngle = 6
                },
                EmoteKeyframe(at: 0.90, duration: 0.28, damping: 0.52) { vm, _ in
                    vm.leftLimbAngle = 12
                    vm.rightLimbAngle = -12
                    vm.leftLimbOffsetY = -0.06
                    vm.rightLimbOffsetY = -0.06
                    vm.headTiltAngle = 0
                    vm.bounceOffset = -11
                    vm.bodyScale = CGSize(width: 0.92, height: 1.12)
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.32, duration: 0.26, damping: 0.60) { vm, _ in
                    vm.bounceOffset = 0
                    vm.bodyScale = CGSize(width: 1.06, height: 0.94)
                    vm.bodyTiltAngle = -8
                },
                EmoteKeyframe(at: 1.68, duration: 0.28, damping: 0.65) { vm, _ in
                    vm.bodyTiltAngle = 8
                    vm.bodyScale = CGSize(width: 1, height: 1)
                },
                EmoteKeyframe(at: 2.10, duration: 0.34, damping: 0.76) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.bodyTiltAngle = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.barnaby, "posture"):
            // Sentinel stand tall vertically with radar ear scan left -> right
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.30, damping: 0.54) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 0.92, height: 1.12)
                    vm.bounceOffset = -6
                    vm.leftLimbOffsetY = -0.05
                    vm.rightLimbOffsetY = -0.05
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 0.55, duration: 0.35, damping: 0.70) { vm, size in
                    vm.headYawOffset = -0.07
                    vm.pupilOffset = CGSize(width: -size * 0.05, height: 0)
                    vm.leftLimbAngle = 14
                },
                EmoteKeyframe(at: 1.15, duration: 0.40, damping: 0.70) { vm, size in
                    vm.headYawOffset = 0.07
                    vm.pupilOffset = CGSize(width: size * 0.05, height: 0)
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = -14
                },
                EmoteKeyframe(at: 1.85, duration: 0.36, damping: 0.75) { vm, _ in
                    vm.headYawOffset = 0
                    vm.pupilOffset = .zero
                    vm.rightLimbAngle = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.barnaby, "water"):
            // 3 cute rapid nose-dip sips ("lap-lap-lap") then happy perk-up
            return EmoteSequence(loopDuration: 3.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.20, damping: 0.70) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.35
                },
                EmoteKeyframe(at: 0.35, duration: 0.18, damping: 0.65) { vm, _ in
                    vm.headTiltAngle = 11
                    vm.bounceOffset = 3
                    vm.propWaterDropY = -0.05
                },
                EmoteKeyframe(at: 0.60, duration: 0.16, damping: 0.65) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.bounceOffset = 0
                },
                EmoteKeyframe(at: 0.85, duration: 0.18, damping: 0.65) { vm, _ in
                    vm.headTiltAngle = 11
                    vm.bounceOffset = 3
                },
                EmoteKeyframe(at: 1.10, duration: 0.16, damping: 0.65) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.bounceOffset = 0
                },
                EmoteKeyframe(at: 1.38, duration: 0.28, damping: 0.54) { vm, _ in
                    vm.propWaterOpacity = 0.0
                    vm.bounceOffset = -6
                    vm.leftLimbAngle = 15
                    vm.rightLimbAngle = -15
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.95, duration: 0.34, damping: 0.76) { vm, _ in
                    vm.bounceOffset = 0
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.barnaby, "blink"):
            // Eyes gaze up/far (20ft focus), rapid ear flutter + crisp double blink
            return EmoteSequence(loopDuration: 3.3, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.34, damping: 0.72) { vm, size in
                    vm.resetPose(animated: false)
                    vm.pupilOffset = CGSize(width: -size * 0.04, height: -size * 0.06)
                    vm.headTiltAngle = -5
                },
                EmoteKeyframe(at: 0.65, duration: 0.36, damping: 0.72) { vm, size in
                    vm.pupilOffset = CGSize(width: size * 0.04, height: -size * 0.06)
                    vm.headTiltAngle = 5
                },
                EmoteKeyframe(at: 1.15, duration: 0.14, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.leftLimbAngle = 10
                    vm.rightLimbAngle = -10
                    vm.headTiltAngle = 0
                    vm.pupilOffset = .zero
                },
                EmoteKeyframe(at: 1.38, duration: 0.14, damping: 0.70) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                },
                EmoteKeyframe(at: 1.62, duration: 0.14, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                },
                EmoteKeyframe(at: 1.88, duration: 0.18, damping: 0.75) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        case (.barnaby, "breath"):
            // Tall perk inhale -> slow calming floppy ear droop exhale
            return EmoteSequence(loopDuration: 4.3, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.70, damping: 0.88) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyScale = CGSize(width: 1.07, height: 1.07)
                    vm.leftLimbAngle = 8
                    vm.rightLimbAngle = -8
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.85
                    vm.propBreathScale = 1.24
                },
                EmoteKeyframe(at: 2.05, duration: 1.85, damping: 0.90) { vm, _ in
                    vm.bodyScale = CGSize(width: 1.0, height: 0.97)
                    // Relaxed sideways ear droop on exhale
                    vm.leftLimbAngle = -28
                    vm.rightLimbAngle = 28
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.62
                },
                EmoteKeyframe(at: 4.00, duration: 0.25, damping: 0.78) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        // =====================================================================
        // FINLEY (Sea Otter)
        // =====================================================================
        case (.finley, "stretch"):
            // Left paw overhead -> right paw overhead -> buoyant ocean wave roll left/right
            return EmoteSequence(loopDuration: 3.9, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.34, damping: 0.62) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbOffsetY = -0.44
                    vm.leftLimbAngle = -35
                    vm.bodyTiltAngle = 7
                },
                EmoteKeyframe(at: 0.60, duration: 0.32, damping: 0.70) { vm, _ in
                    vm.leftLimbOffsetY = 0
                    vm.leftLimbAngle = 0
                    vm.rightLimbOffsetY = -0.44
                    vm.rightLimbAngle = 35
                    vm.bodyTiltAngle = -7
                },
                EmoteKeyframe(at: 1.15, duration: 0.34, damping: 0.68) { vm, _ in
                    vm.rightLimbOffsetY = 0
                    vm.rightLimbAngle = 0
                    vm.bodyTiltAngle = -15
                    vm.bounceOffset = -4
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.70, duration: 0.42, damping: 0.68) { vm, _ in
                    vm.bodyTiltAngle = 15
                    vm.bounceOffset = -4
                },
                EmoteKeyframe(at: 2.35, duration: 0.38, damping: 0.76) { vm, _ in
                    vm.bodyTiltAngle = 0
                    vm.bounceOffset = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.finley, "posture"):
            // Buoyant back-float level straighten & proud pebble balance
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.40, damping: 0.72) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyTiltAngle = -11
                    vm.bodyScale = CGSize(width: 1.04, height: 0.95)
                    vm.bounceOffset = 3
                },
                EmoteKeyframe(at: 0.75, duration: 0.36, damping: 0.56) { vm, _ in
                    vm.bodyTiltAngle = 0
                    vm.bodyScale = CGSize(width: 0.96, height: 1.07)
                    vm.bounceOffset = -5
                    vm.leftLimbOffsetY = -0.06
                    vm.rightLimbOffsetY = -0.06
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.25, duration: 0.38, damping: 0.78) { vm, _ in
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.bounceOffset = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.finley, "water"):
            // Playful river pebble splash + double paw tap
            return EmoteSequence(loopDuration: 3.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.24, damping: 0.65) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbOffsetY = -0.10
                    vm.rightLimbOffsetY = -0.10
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.10
                },
                EmoteKeyframe(at: 0.40, duration: 0.24, damping: 0.52) { vm, _ in
                    vm.leftLimbOffsetY = 0.04
                    vm.rightLimbOffsetY = 0.04
                    vm.bounceOffset = -6
                    vm.headTiltAngle = -7
                    vm.propWaterDropY = -0.45
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 0.85, duration: 0.24, damping: 0.62) { vm, _ in
                    vm.bounceOffset = 0
                    vm.headTiltAngle = 7
                    vm.leftLimbOffsetY = -0.08
                    vm.rightLimbOffsetY = -0.08
                },
                EmoteKeyframe(at: 1.35, duration: 0.34, damping: 0.74) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.propWaterOpacity = 0.0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.finley, "blink"):
            // Signature cozy face-rubbing paws lifting up to gently soothe cheeks & eyes
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.32, damping: 0.70) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbOffsetY = -0.34
                    vm.rightLimbOffsetY = -0.34
                    vm.leftLimbAngle = 14
                    vm.rightLimbAngle = -14
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                },
                EmoteKeyframe(at: 0.50, duration: 0.30, damping: 0.68) { vm, _ in
                    vm.headTiltAngle = -8
                    vm.leftLimbOffsetY = -0.38
                    vm.rightLimbOffsetY = -0.30
                },
                EmoteKeyframe(at: 0.95, duration: 0.30, damping: 0.68) { vm, _ in
                    vm.headTiltAngle = 8
                    vm.leftLimbOffsetY = -0.30
                    vm.rightLimbOffsetY = -0.38
                },
                EmoteKeyframe(at: 1.45, duration: 0.36, damping: 0.65) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 2.30, duration: 0.30, damping: 0.78) { vm, _ in
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.finley, "breath"):
            // Calm tidal back-float chest rise & fall with soothing ripples
            return EmoteSequence(loopDuration: 4.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.80, damping: 0.90) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bounceOffset = -6
                    vm.bodyScale = CGSize(width: 1.08, height: 1.07)
                    vm.leftLimbOffsetY = -0.08
                    vm.rightLimbOffsetY = -0.08
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.85
                    vm.propBreathScale = 1.25
                },
                EmoteKeyframe(at: 2.15, duration: 1.85, damping: 0.92) { vm, _ in
                    vm.bounceOffset = 2
                    vm.bodyScale = CGSize(width: 0.97, height: 0.96)
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.64
                },
                EmoteKeyframe(at: 4.05, duration: 0.25, damping: 0.80) { vm, _ in
                    vm.bounceOffset = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        // =====================================================================
        // SPECIALTY SIGNATURE EMOTES (Unlocked / Triggered via Specialties)
        // =====================================================================
        case (.ollie, "specialty_ollie"):
            // Horizon 20-20-20 sweeping gaze + triple gentle blink + wing bow
            return EmoteSequence(loopDuration: 3.6, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.35, damping: 0.72) { vm, size in
                    vm.resetPose(animated: false)
                    vm.headTiltAngle = -8
                    vm.pupilOffset = CGSize(width: -size * 0.08, height: 0)
                    vm.leftLimbAngle = 110
                    vm.leftLimbOffsetY = -0.14
                },
                EmoteKeyframe(at: 0.75, duration: 0.38, damping: 0.72) { vm, size in
                    vm.headTiltAngle = 8
                    vm.pupilOffset = CGSize(width: size * 0.08, height: 0)
                    vm.leftLimbAngle = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbAngle = -110
                    vm.rightLimbOffsetY = -0.14
                },
                EmoteKeyframe(at: 1.45, duration: 0.22, damping: 0.80) { vm, _ in
                    vm.headTiltAngle = 0
                    vm.pupilOffset = .zero
                    vm.rightLimbAngle = 0
                    vm.rightLimbOffsetY = 0
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                },
                EmoteKeyframe(at: 1.85, duration: 0.26, damping: 0.62) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.propSparkOpacity = 1.0
                    vm.bounceOffset = -5
                },
                EmoteKeyframe(at: 2.55, duration: 0.28, damping: 0.78) { vm, _ in
                    vm.propSparkOpacity = 0.0
                    vm.bounceOffset = 0
                }
            ])

        case (.pip, "specialty_pip"):
            // High-five wrist & leap stretch
            return EmoteSequence(loopDuration: 3.2, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.24, damping: 0.52) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bounceOffset = -12
                    vm.bodyScale = CGSize(width: 0.92, height: 1.12)
                    vm.leftLimbAngle = 135
                    vm.rightLimbAngle = -135
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 0.60, duration: 0.28, damping: 0.66) { vm, _ in
                    vm.bounceOffset = 0
                    vm.bodyScale = CGSize(width: 1.04, height: 0.96)
                    vm.leftLimbAngle = 45
                    vm.rightLimbAngle = -45
                },
                EmoteKeyframe(at: 1.25, duration: 0.28, damping: 0.72) { vm, _ in
                    vm.leftLimbAngle = 0
                    vm.rightLimbAngle = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.koa, "specialty_koa"):
            // Slow shoulder drop + gentle meditative exhale glow
            return EmoteSequence(loopDuration: 4.0, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 1.40, damping: 0.92) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bounceOffset = 3
                    vm.bodyScale = CGSize(width: 1.06, height: 0.94)
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.80
                    vm.propBreathScale = 1.22
                },
                EmoteKeyframe(at: 1.90, duration: 1.40, damping: 0.90) { vm, _ in
                    vm.bounceOffset = 0
                    vm.bodyScale = CGSize(width: 1, height: 1)
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.65
                },
                EmoteKeyframe(at: 3.45, duration: 0.25, damping: 0.80) { vm, _ in
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                }
            ])

        case (.barnaby, "specialty_barnaby"):
            // Ear salute + sparkling hydration goblet toast
            return EmoteSequence(loopDuration: 3.4, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.28, damping: 0.56) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.leftLimbOffsetY = -0.10
                    vm.rightLimbOffsetY = -0.10
                    vm.bounceOffset = -6
                    vm.propWaterOpacity = 1.0
                    vm.propWaterDropY = -0.18
                },
                EmoteKeyframe(at: 0.95, duration: 0.34, damping: 0.72) { vm, _ in
                    vm.bounceOffset = 0
                    vm.propWaterDropY = 0.16
                    vm.propSparkOpacity = 1.0
                },
                EmoteKeyframe(at: 1.85, duration: 0.30, damping: 0.78) { vm, _ in
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.propWaterOpacity = 0.0
                    vm.propSparkOpacity = 0.0
                }
            ])

        case (.finley, "specialty_finley"):
            // Cozy ocean float + twilight pebble settle
            return EmoteSequence(loopDuration: 3.8, keyframes: [
                EmoteKeyframe(at: 0.05, duration: 0.95, damping: 0.90) { vm, _ in
                    vm.resetPose(animated: false)
                    vm.bodyTiltAngle = -5
                    vm.bounceOffset = -5
                    vm.leftLimbOffsetY = -0.18
                    vm.rightLimbOffsetY = -0.18
                    vm.isLeftEyeClosed = true
                    vm.isRightEyeClosed = true
                    vm.propBreathOpacity = 0.72
                    vm.propBreathScale = 1.18
                },
                EmoteKeyframe(at: 1.35, duration: 1.10, damping: 0.92) { vm, _ in
                    vm.bodyTiltAngle = 4
                    vm.bounceOffset = 1
                },
                EmoteKeyframe(at: 2.75, duration: 0.45, damping: 0.84) { vm, _ in
                    vm.bodyTiltAngle = 0
                    vm.bounceOffset = 0
                    vm.leftLimbOffsetY = 0
                    vm.rightLimbOffsetY = 0
                    vm.isLeftEyeClosed = false
                    vm.isRightEyeClosed = false
                    vm.propBreathOpacity = 0.0
                    vm.propBreathScale = 0.65
                }
            ])

        default:
            return EmoteSequence(loopDuration: 3.0, keyframes: [])
        }
    }
}
