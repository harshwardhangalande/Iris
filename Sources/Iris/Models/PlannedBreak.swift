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

    public static let defaults: [PlannedBreak] = [
        PlannedBreak(name: "Gym", timeString: "11:15", durationMinutes: 60, repeatDays: [2, 4, 6], icon: "dumbbell.fill"),
        PlannedBreak(name: "Lunch Break", timeString: "13:00", durationMinutes: 60, repeatDays: [1, 2, 3, 4, 5, 6, 7], icon: "fork.knife"),
        PlannedBreak(name: "Dinner Break", timeString: "19:30", durationMinutes: 30, repeatDays: [1, 2, 3, 4, 5, 6, 7], icon: "takeoutbag.and.cup.and.straw.fill"),
        PlannedBreak(name: "Wind Down", timeString: "23:50", durationMinutes: 60, repeatDays: [1, 2, 3, 4, 5, 6, 7], icon: "moon.fill")
    ]
}
