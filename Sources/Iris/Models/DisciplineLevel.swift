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
            return "You can easily skip breaks anytime using the Skip button or Escape key."
        case .firm:
            return "Skipping requires pressing and holding the button for 3 seconds."
        case .strict:
            return "Breaks cannot be skipped. Iris enforces the full rest duration."
        }
    }
}
