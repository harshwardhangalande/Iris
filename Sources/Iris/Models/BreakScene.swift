import Foundation

/// Dynamic is a selection policy, never a sixth piece of artwork.
enum BreakScene: String, CaseIterable, Identifiable {
    case flight, daylight, water, petal, lunar, dynamic

    static let style = "paperBloom"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .flight: return "Flight Path"
        case .daylight: return "Daylight Folds"
        case .water: return "Still Water"
        case .petal: return "Petal Drift"
        case .lunar: return "Lunar Thread"
        case .dynamic: return "Dynamic"
        }
    }

    func resolved(at date: Date, calendar: Calendar = .current) -> Self {
        guard self == .dynamic else { return self }
        switch calendar.component(.hour, from: date) {
        case 6..<10: return .daylight
        case 10..<16: return .water
        case 16..<19: return .flight
        case 19..<22: return .petal
        default: return .lunar
        }
    }

    var artwork: URL? {
        Bundle.module.url(forResource: rawValue, withExtension: "png", subdirectory: "Resources/Scenes")
    }
}

extension AppSettings {
    func scene(for type: BreakType, at date: Date) -> BreakScene? {
        guard breakStyle == BreakScene.style else { return nil }
        let selection = separateLongScene && type == .longBreak ? longScene : breakScene
        return selection.resolved(at: date)
    }
}
