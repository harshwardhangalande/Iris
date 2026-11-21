import Foundation
import Combine

public struct DailyStats: Codable {
    public var dateString: String
    public var breaksCompleted: Int = 0
    public var breaksSnoozed: Int = 0
    public var breaksSkipped: Int = 0
    public var workTimeSeconds: TimeInterval = 0

    public var totalBreaksScheduled: Int {
        breaksCompleted + breaksSnoozed + breaksSkipped
    }

    public var eyeScore: Int {
        guard totalBreaksScheduled > 0 else { return 100 }
        let score = (Double(breaksCompleted) / Double(totalBreaksScheduled)) * 100.0
        return max(0, min(100, Int(score.rounded())))
    }
}

public final class StatsManager: ObservableObject {
    public static let shared = StatsManager()

    @Published public private(set) var todayStats: DailyStats
    @Published public private(set) var snoozesUsedToday: Int = 0

    private let defaults = UserDefaults.standard
    private let statsKey = "Iris_daily_stats"
    private var isDirty = false
    private var autoSaveTimer: AnyCancellable?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    public static func dateKey(for date: Date) -> String {
        return dateFormatter.string(from: date)
    }

    private static func todayKey() -> String {
        return dateFormatter.string(from: Date())
    }

    private init() {
        let key = Self.todayKey()
        if let data = defaults.data(forKey: "\(statsKey)_\(key)"),
           let stats = try? JSONDecoder().decode(DailyStats.self, from: data) {
            self.todayStats = stats
            self.snoozesUsedToday = stats.breaksSnoozed
        } else {
            self.todayStats = DailyStats(dateString: key)
            self.snoozesUsedToday = 0
        }

        // Periodically flush dirty stats to disk every 60 seconds
        autoSaveTimer = Timer.publish(every: 60.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.flushIfDirty()
            }
    }

    public func stats(for offset: Int) -> DailyStats {
        if offset == 0 { return todayStats }
        let targetDate = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let key = Self.dateKey(for: targetDate)
        if let data = defaults.data(forKey: "\(statsKey)_\(key)"),
           let loaded = try? JSONDecoder().decode(DailyStats.self, from: data) {
            return loaded
        }
        return DailyStats(dateString: key)
    }

    public func recordBreakCompleted() {
        verifyDate()
        todayStats.breaksCompleted += 1
        saveImmediate()
    }

    public func recordBreakSnoozed() {
        verifyDate()
        todayStats.breaksSnoozed += 1
        snoozesUsedToday += 1
        saveImmediate()
    }

    public func recordBreakSkipped() {
        verifyDate()
        todayStats.breaksSkipped += 1
        saveImmediate()
    }

    public func addWorkTime(seconds: TimeInterval) {
        verifyDate()
        todayStats.workTimeSeconds += seconds
        isDirty = true
    }

    public var remainingSnoozesToday: Int {
        max(0, AppSettings.shared.dailySnoozeLimit - snoozesUsedToday)
    }

    private func verifyDate() {
        let key = Self.todayKey()
        if todayStats.dateString != key {
            flushIfDirty()
            todayStats = DailyStats(dateString: key)
            snoozesUsedToday = 0
            saveImmediate()
        }
    }

    public func flushIfDirty() {
        if isDirty {
            saveImmediate()
        }
    }

    public func saveImmediate() {
        isDirty = false
        let key = todayStats.dateString
        if let data = try? JSONEncoder().encode(todayStats) {
            defaults.set(data, forKey: "\(statsKey)_\(key)")
        }
    }
}
