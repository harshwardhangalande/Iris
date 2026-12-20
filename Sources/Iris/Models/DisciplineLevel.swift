import Foundation

public enum DisciplineLevel: String, CaseIterable, Codable {
    case gentle
    case firm
    case strict

    public var title: String {
        switch self {
        case .gentle:
            return "Gentle"
        case .firm:
            return "Firm"
        case .strict:
            return "Strict"
        }
    }

    public var description: String {
        switch self {
        case .gentle:
            return "Press Escape or choose Skip to end a break at any time."
        case .firm:
            return "The Skip button unlocks after 3 seconds. You can also set a double Escape action."
        case .strict:
            return "Skip and snooze are off. Use ⌘⇧Esc if you need to exit a break."
        }
    }
}
