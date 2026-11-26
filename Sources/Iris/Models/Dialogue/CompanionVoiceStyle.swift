import SwiftUI

/// Maps each companion's written voice to matching speech-bubble timing, reveal curves, and Reduce Motion parity.
public struct CompanionVoiceStyle: Sendable {
    public enum RevealCurve: Sendable {
        case briskBounce
        case measuredFade
        case sleepyDrift
        case theatricalPop
        case deadpanSettle
    }

    public let character: MascotCharacter
    public let revealCurve: RevealCurve
    public let displayDuration: TimeInterval
    public let transitionDuration: TimeInterval
    public let usesSoftTypewriterPacing: Bool

    public static func forCharacter(_ character: MascotCharacter) -> CompanionVoiceStyle {
        switch character {
        case .ollie:
            return CompanionVoiceStyle(
                character: .ollie,
                revealCurve: .measuredFade,
                displayDuration: 3.2,
                transitionDuration: 0.30,
                usesSoftTypewriterPacing: false
            )
        case .pip:
            return CompanionVoiceStyle(
                character: .pip,
                revealCurve: .briskBounce,
                displayDuration: 2.5,
                transitionDuration: 0.18,
                usesSoftTypewriterPacing: false
            )
        case .koa:
            return CompanionVoiceStyle(
                character: .koa,
                revealCurve: .sleepyDrift,
                displayDuration: 3.6,
                transitionDuration: 0.44,
                usesSoftTypewriterPacing: true
            )
        case .barnaby:
            return CompanionVoiceStyle(
                character: .barnaby,
                revealCurve: .theatricalPop,
                displayDuration: 3.0,
                transitionDuration: 0.22,
                usesSoftTypewriterPacing: false
            )
        case .finley:
            return CompanionVoiceStyle(
                character: .finley,
                revealCurve: .deadpanSettle,
                displayDuration: 2.9,
                transitionDuration: 0.28,
                usesSoftTypewriterPacing: false
            )
        }
    }

    public func bubbleAnimation(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.14)
        }
        switch revealCurve {
        case .briskBounce:
            return .spring(response: 0.20, dampingFraction: 0.62)
        case .measuredFade:
            return .easeOut(duration: transitionDuration)
        case .sleepyDrift:
            return .easeInOut(duration: transitionDuration)
        case .theatricalPop:
            return .spring(response: 0.24, dampingFraction: 0.68)
        case .deadpanSettle:
            return .spring(response: 0.28, dampingFraction: 0.92)
        }
    }

    public func bubbleTransition(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        switch revealCurve {
        case .briskBounce:
            return .scale(scale: 0.90, anchor: .bottom).combined(with: .opacity)
        case .measuredFade:
            return .opacity
        case .sleepyDrift:
            return .offset(y: 4).combined(with: .opacity)
        case .theatricalPop:
            return .scale(scale: 0.94, anchor: .leading).combined(with: .opacity)
        case .deadpanSettle:
            return .offset(x: -5).combined(with: .opacity)
        }
    }

    public static func mood(for tag: DialogueEmoteTag) -> MascotMood {
        switch tag {
        case .idle: return .idle
        case .encouraging: return .encouraging
        case .celebrating: return .celebrating
        case .sleepy: return .sleepy
        }
    }

    public static func defaultMood(for situation: DialogueSituation) -> MascotMood {
        switch situation {
        case .breakComplete, .goalHit, .streakMilestone, .tapPet, .restShieldUsed:
            return .celebrating
        case .lateNight, .wellnessBreath:
            return .sleepy
        case .idleChatter, .meetingEnded:
            return .idle
        default:
            return .encouraging
        }
    }
}
