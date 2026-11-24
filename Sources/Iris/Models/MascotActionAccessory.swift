import SwiftUI
import AppKit

public struct MascotActionAccessory {
    public let emoji: String
    public let badgeTitle: String
    public let actionName: String
    public let mascotMood: MascotMood
    public let accentFill: Color
    public let accentBevel: Color

    public init(
        emoji: String,
        badgeTitle: String,
        actionName: String,
        mascotMood: MascotMood,
        accentFill: Color,
        accentBevel: Color
    ) {
        self.emoji = emoji
        self.badgeTitle = badgeTitle
        self.actionName = actionName
        self.mascotMood = mascotMood
        self.accentFill = accentFill
        self.accentBevel = accentBevel
    }

    public static func forAction(kind: String, character: MascotCharacter) -> MascotActionAccessory {
        switch kind {
        case "water":
            let emoji: String
            let badgeTitle: String
            switch character {
            case .ollie:
                emoji = "💧"
                badgeTitle = "OWL HYDRATE"
            case .pip:
                emoji = "🧃"
                badgeTitle = "DEW SIP"
            case .koa:
                emoji = "🍵"
                badgeTitle = "ZEN TEA"
            case .barnaby:
                emoji = "🥤"
                badgeTitle = "SPRING SIP"
            case .finley:
                emoji = "🫧"
                badgeTitle = "SEA SPLASH"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "DRINK WATER",
                mascotMood: .encouraging,
                accentFill: PlayfulColor.skyBlue,
                accentBevel: PlayfulColor.skyBlueBevel
            )

        case "posture":
            let emoji: String
            let badgeTitle: String
            switch character {
            case .ollie:
                emoji = "📐"
                badgeTitle = "SPINE ALIGN"
            case .pip:
                emoji = "🧘"
                badgeTitle = "LILYPAD POISE"
            case .koa:
                emoji = "🎋"
                badgeTitle = "BAMBOO TALL"
            case .barnaby:
                emoji = "🦒"
                badgeTitle = "PERK EARS"
            case .finley:
                emoji = "🪑"
                badgeTitle = "FLOAT ALIGN"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "CHECK POSTURE",
                mascotMood: .idle,
                accentFill: PlayfulColor.sunflower,
                accentBevel: PlayfulColor.sunflowerBevel
            )

        case "blink":
            let emoji: String
            let badgeTitle: String
            switch character {
            case .ollie:
                emoji = "👓"
                badgeTitle = "20/20 BLINK"
            case .pip:
                emoji = "👁️"
                badgeTitle = "MOIST EYES"
            case .koa:
                emoji = "✨"
                badgeTitle = "SOFT BLINK"
            case .barnaby:
                emoji = "👁️‍🗨️"
                badgeTitle = "FLUTTER BLINK"
            case .finley:
                emoji = "💫"
                badgeTitle = "PAW BLINK"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "REST EYES",
                mascotMood: .encouraging,
                accentFill: PlayfulColor.mintGreen,
                accentBevel: PlayfulColor.mintGreenBevel
            )

        case "stretch":
            let emoji: String
            let badgeTitle: String
            switch character {
            case .ollie:
                emoji = "🪽"
                badgeTitle = "WING STRETCH"
            case .pip:
                emoji = "🤸"
                badgeTitle = "LEAP STRETCH"
            case .koa:
                emoji = "🌟"
                badgeTitle = "BRANCH REACH"
            case .barnaby:
                emoji = "🥕"
                badgeTitle = "SKY REACH"
            case .finley:
                emoji = "🌊"
                badgeTitle = "WAVE STRETCH"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "STAND & STRETCH",
                mascotMood: .celebrating,
                accentFill: PlayfulColor.coral,
                accentBevel: PlayfulColor.coralBevel
            )

        case "breath":
            let emoji: String
            let badgeTitle: String
            switch character {
            case .ollie:
                emoji = "🌬️"
                badgeTitle = "CALM EXHALE"
            case .pip:
                emoji = "🍃"
                badgeTitle = "LOTUS BREATH"
            case .koa:
                emoji = "🧘"
                badgeTitle = "ZEN PRANA"
            case .barnaby:
                emoji = "🌸"
                badgeTitle = "NOSE TWITCH"
            case .finley:
                emoji = "☁️"
                badgeTitle = "BELLY BREATH"
            }
            return MascotActionAccessory(
                emoji: emoji,
                badgeTitle: badgeTitle,
                actionName: "DEEP BREATH",
                mascotMood: .sleepy,
                accentFill: PlayfulColor.grape,
                accentBevel: PlayfulColor.grapeBevel
            )

        default:
            return MascotActionAccessory(
                emoji: "✨",
                badgeTitle: "WELLNESS",
                actionName: "WELLNESS",
                mascotMood: .encouraging,
                accentFill: PlayfulColor.mintGreen,
                accentBevel: PlayfulColor.mintGreenBevel
            )
        }
    }
}
