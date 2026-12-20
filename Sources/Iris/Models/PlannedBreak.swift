import Foundation

public struct PlannedBreak: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var timeString: String // e.g. "13:00" (HH:mm)
    public var durationMinutes: Int
    public var repeatDays: [Int] // 1 = Mon, 2 = Tue, ..., 7 = Sun
    public var icon: String // SF Symbol
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        timeString: String,
        durationMinutes: Int,
        repeatDays: [Int] = [1, 2, 3, 4, 5, 6, 7],
        icon: String = "cup.and.saucer.fill",
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.timeString = timeString
        self.durationMinutes = durationMinutes
        self.repeatDays = repeatDays
        self.icon = icon
        self.isEnabled = isEnabled
    }

    static func normalizedTime(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.range(of: #"^([01]?[0-9]|2[0-3]):[0-5][0-9]$"#, options: .regularExpression) != nil else {
            return nil
        }
        return value.count == 4 ? "0" + value : value
    }

    // A fresh install has no fixed appointments. Users opt in by adding their own.
    public static let defaults: [PlannedBreak] = []
}
