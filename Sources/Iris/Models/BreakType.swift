import Foundation

public enum BreakType: Equatable, Codable {
    case shortBreak
    case longBreak
    case custom(duration: TimeInterval, title: String)

    public var title: String {
        switch self {
        case .shortBreak:
            return "Look Away"
        case .longBreak:
            return "Take a Rest"
        case .custom(_, let title):
            return title.isEmpty ? "Break Time" : title
        }
    }

    public var subtitle: String {
        switch self {
        case .shortBreak:
            return "20-20-20 Rule"
        case .longBreak:
            return "Step away & stretch"
        case .custom:
            return "Custom break"
        }
    }

    public var defaultDuration: TimeInterval {
        switch self {
        case .shortBreak:
            return 20.0
        case .longBreak:
            return 300.0 // 5 minutes
        case .custom(let duration, _):
            return duration
        }
    }

    public var guidanceMessages: [String] {
        switch self {
        case .shortBreak:
            return [
                "Look at an object at least 20 feet away to relax your eye muscles.",
                "Blink gently and repeatedly to refresh your natural tear film.",
                "Focus your gaze on the horizon or out of a distant window.",
                "Roll your shoulders back and release tension from your neck.",
                "Take a slow, deep breath in... and exhale completely.",
                "Unclench your jaw and let your facial muscles soften."
            ]
        case .longBreak:
            return [
                "Stand up, stretch your back, and move your body.",
                "Hydrate: take a sip of fresh water.",
                "Walk away from all screens and let your eyes rest completely.",
                "Do gentle neck rotations and wrist stretches.",
                "Step outside or look up at the sky for natural daylight.",
                "Give your mind a mindful pause before returning to focus."
            ]
        case .custom:
            return [
                "Take this moment for yourself.",
                "Breathe deeply and relax your focus.",
                "Rest your eyes and unwind."
            ]
        }
    }

    public func randomGuidanceMessage() -> String {
        guidanceMessages.randomElement() ?? guidanceMessages[0]
    }
}
