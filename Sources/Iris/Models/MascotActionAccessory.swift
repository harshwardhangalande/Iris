import SwiftUI
import AppKit

public struct MascotActionAccessory {
    public let emoji: String
    public let badgeTitle: String
    public let actionName: String
    public let emoteTitle: String
    public let mascotMood: MascotMood
    public let accentFill: Color
    public let accentBevel: Color

    public init(
        emoji: String,
        badgeTitle: String,
        actionName: String,
        emoteTitle: String,
        mascotMood: MascotMood,
        accentFill: Color,
        accentBevel: Color
    ) {
        self.emoji = emoji
        self.badgeTitle = badgeTitle
        self.actionName = actionName
        self.emoteTitle = emoteTitle
        self.mascotMood = mascotMood
        self.accentFill = accentFill
        self.accentBevel = accentBevel
    }

    public static func forAction(kind: String, character: MascotCharacter) -> MascotActionAccessory {
        switch kind {
        case "water":
            let emoji: String
            let badgeTitle: String
            let emoteTitle: String
            switch character {
            case .ollie:
                emoji = "💧"
                badgeTitle = "OWL HYDRATE"
                emoteTitle = "Head-Tip Sip & Wing Flap"
            case .pip:
                emoji = "🧃"
                badgeTitle = "DEW SIP"
                emoteTitle = "Catch Dewdrop & Splash"
            case .koa:
                emoji = "🍵"
                badgeTitle = "ZEN TEA"
                emoteTitle = "Warm Sip & Bliss Eyes"
            case .barnaby:
                emoji = "🥤"
                badgeTitle = "SPRING SIP"
                emoteTitle = "Triple Bunny Nose-Dip"
            case .finley:
                emoji = "🫧"
                badgeTitle = "SEA SPLASH"
                emoteTitle = "Pebble Tap & Water Splash"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "DRINK WATER",
                emoteTitle: emoteTitle,
                mascotMood: .encouraging,
                accentFill: PlayfulColor.skyBlue,
                accentBevel: PlayfulColor.skyBlueBevel
            )

        case "posture":
            let emoji: String
            let badgeTitle: String
            let emoteTitle: String
            switch character {
            case .ollie:
                emoji = "📐"
                badgeTitle = "SPINE ALIGN"
                emoteTitle = "Tall Perch & Ear-Tuft Align"
            case .pip:
                emoji = "🧘"
                badgeTitle = "LILYPAD POISE"
                emoteTitle = "Wobble Recovery & Center"
            case .koa:
                emoji = "🎋"
                badgeTitle = "BAMBOO TALL"
                emoteTitle = "Un-Slouch & Bamboo Rise"
            case .barnaby:
                emoji = "🦒"
                badgeTitle = "PERK EARS"
                emoteTitle = "Meerkat Sentinel Stand"
            case .finley:
                emoji = "🪑"
                badgeTitle = "FLOAT ALIGN"
                emoteTitle = "Buoyant Pebble Balance"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "CHECK POSTURE",
                emoteTitle: emoteTitle,
                mascotMood: .idle,
                accentFill: PlayfulColor.sunflower,
                accentBevel: PlayfulColor.sunflowerBevel
            )

        case "blink":
            let emoji: String
            let badgeTitle: String
            let emoteTitle: String
            switch character {
            case .ollie:
                emoji = "👓"
                badgeTitle = "20/20 BLINK"
                emoteTitle = "Slow Owl Blinks & Scan"
            case .pip:
                emoji = "👁️"
                badgeTitle = "MOIST EYES"
                emoteTitle = "Amphibian Press-Blink"
            case .koa:
                emoji = "✨"
                badgeTitle = "SOFT BLINK"
                emoteTitle = "Calm Left/Right Zen Winks"
            case .barnaby:
                emoji = "👁️‍🗨️"
                badgeTitle = "FLUTTER BLINK"
                emoteTitle = "20-Ft Gaze & Ear Flutter"
            case .finley:
                emoji = "💫"
                badgeTitle = "PAW BLINK"
                emoteTitle = "Cozy Paw Face-Rub Soothe"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "REST EYES",
                emoteTitle: emoteTitle,
                mascotMood: .encouraging,
                accentFill: PlayfulColor.mintGreen,
                accentBevel: PlayfulColor.mintGreenBevel
            )

        case "stretch":
            let emoji: String
            let badgeTitle: String
            let emoteTitle: String
            switch character {
            case .ollie:
                emoji = "🪽"
                badgeTitle = "WING STRETCH"
                emoteTitle = "Left/Right Wing Raise & Neck Roll"
            case .pip:
                emoji = "🤸"
                badgeTitle = "LEAP STRETCH"
                emoteTitle = "Springy Frog Leap & Wobble"
            case .koa:
                emoji = "🌟"
                badgeTitle = "BRANCH REACH"
                emoteTitle = "Side Lean & Ear Stretch"
            case .barnaby:
                emoji = "🥕"
                badgeTitle = "SKY REACH"
                emoteTitle = "Ear Salute & Happy Hop"
            case .finley:
                emoji = "🌊"
                badgeTitle = "WAVE STRETCH"
                emoteTitle = "Overhead Paw & Ocean Roll"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "STAND & STRETCH",
                emoteTitle: emoteTitle,
                mascotMood: .celebrating,
                accentFill: PlayfulColor.coral,
                accentBevel: PlayfulColor.coralBevel
            )

        case "breath":
            let emoji: String
            let badgeTitle: String
            let emoteTitle: String
            switch character {
            case .ollie:
                emoji = "🌬️"
                badgeTitle = "CALM EXHALE"
                emoteTitle = "Fluffy Chest Inhale & Halo"
            case .pip:
                emoji = "🍃"
                badgeTitle = "LOTUS BREATH"
                emoteTitle = "Vocal-Sac Belly Inflate"
            case .koa:
                emoji = "🧘"
                badgeTitle = "ZEN PRANA"
                emoteTitle = "Floating Meditation Breath"
            case .barnaby:
                emoji = "🌸"
                badgeTitle = "NOSE TWITCH"
                emoteTitle = "Perk Inhale & Ear Droop"
            case .finley:
                emoji = "☁️"
                badgeTitle = "BELLY BREATH"
                emoteTitle = "Tidal Pebble Rise & Fall"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "DEEP BREATH",
                emoteTitle: emoteTitle,
                mascotMood: .sleepy,
                accentFill: PlayfulColor.grape,
                accentBevel: PlayfulColor.grapeBevel
            )

        case "specialty_ollie":
            return MascotActionAccessory(
                emoji: "🦉",
                badgeTitle: "EYE SPECIALTY",
                actionName: "EYE CARE",
                emoteTitle: SpecialtyDomain.eyeCare.specialEmoteTitle,
                mascotMood: .celebrating,
                accentFill: PlayfulColor.mintGreen,
                accentBevel: PlayfulColor.mintGreenBevel
            )

        case "specialty_pip":
            return MascotActionAccessory(
                emoji: "🐸",
                badgeTitle: "MOVE SPECIALTY",
                actionName: "MOVEMENT",
                emoteTitle: SpecialtyDomain.movement.specialEmoteTitle,
                mascotMood: .celebrating,
                accentFill: PlayfulColor.coral,
                accentBevel: PlayfulColor.coralBevel
            )

        case "specialty_koa":
            return MascotActionAccessory(
                emoji: "🐨",
                badgeTitle: "CALM SPECIALTY",
                actionName: "POSTURE & CALM",
                emoteTitle: SpecialtyDomain.postureCalm.specialEmoteTitle,
                mascotMood: .sleepy,
                accentFill: PlayfulColor.sunflower,
                accentBevel: PlayfulColor.sunflowerBevel
            )

        case "specialty_barnaby":
            return MascotActionAccessory(
                emoji: "🐰",
                badgeTitle: "FUEL SPECIALTY",
                actionName: "HYDRATION & FUEL",
                emoteTitle: SpecialtyDomain.hydrationFuel.specialEmoteTitle,
                mascotMood: .celebrating,
                accentFill: PlayfulColor.skyBlue,
                accentBevel: PlayfulColor.skyBlueBevel
            )

        case "specialty_finley":
            return MascotActionAccessory(
                emoji: "🦦",
                badgeTitle: "REST SPECIALTY",
                actionName: "REST & RESET",
                emoteTitle: SpecialtyDomain.restReset.specialEmoteTitle,
                mascotMood: .sleepy,
                accentFill: PlayfulColor.grape,
                accentBevel: PlayfulColor.grapeBevel
            )

        default:
            return MascotActionAccessory(
                emoji: "✨",
                badgeTitle: "WELLNESS",
                actionName: "WELLNESS",
                emoteTitle: "Gentle Encouragement",
                mascotMood: .encouraging,
                accentFill: PlayfulColor.mintGreen,
                accentBevel: PlayfulColor.mintGreenBevel
            )
        }
    }
}
