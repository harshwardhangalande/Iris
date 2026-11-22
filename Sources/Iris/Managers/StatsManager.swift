import Foundation
import Combine
import SwiftUI

// MARK: - Screen Score Health Index
public enum ScreenScoreIndex: String, Codable, CaseIterable {
    case notEnoughData = "Calculating..."
    case optimal = "Optimal"
    case balanced = "Balanced"
    case moderate = "Moderate Strain"
    case fatigued = "High Eye Strain"

    public var title: String { rawValue }

    public var description: String {
        switch self {
        case .notEnoughData:
            return "Not enough screen time to calculate the score."
        case .optimal:
            return "Optimal eye care! Your break rhythm and compliance are excellent."
        case .balanced:
            return "Good screen balance. Keep taking scheduled breaks regularly."
        case .moderate:
            return "Moderate digital eye strain detected. Take upcoming breaks to recover."
        case .fatigued:
            return "High eye strain! Multiple breaks were missed or snoozed. Step away now."
        }
    }

    public var accentColor: Color {
        switch self {
        case .notEnoughData:
            return Color.secondary
        case .optimal:
            return Color(red: 0.10, green: 0.85, blue: 0.80) // Vibrant Teal
        case .balanced:
            return Color(red: 0.30, green: 0.70, blue: 0.98) // Sky Blue
        case .moderate:
            return Color(red: 0.98, green: 0.72, blue: 0.20) // Amber
        case .fatigued:
            return Color(red: 0.98, green: 0.35, blue: 0.35) // Coral Red
        }
    }

    public var iconName: String {
        switch self {
        case .notEnoughData:
            return "hourglass"
        case .optimal:
            return "checkmark.seal.fill"
        case .balanced:
            return "sparkles"
        case .moderate:
            return "exclamationmark.triangle.fill"
        case .fatigued:
            return "bolt.heart.fill"
        }
    }
}

// MARK: - Daily Stats Model
public struct DailyStats: Codable, Equatable {
    public var dateString: String
    public var workTimeSeconds: TimeInterval = 0
    public var breaksCompleted: Int = 0
    public var breaksSnoozed: Int = 0
    public var breaksSkipped: Int = 0
    public var advanceSkips: Int = 0
    public var wellnessCompleted: Int = 0
    public var continuousWorkSeconds: TimeInterval = 0
    public var longestContinuousWorkSeconds: TimeInterval = 0
    public var overtimeIntervalsCount: Int = 0

    public init(dateString: String) {
        self.dateString = dateString
    }

    // MARK: - Metric Calculations & Penalty Algorithms
    public var totalBreaksScheduled: Int {
        breaksCompleted + breaksSnoozed + breaksSkipped + advanceSkips
    }

    /// True if user has accumulated at least 15 minutes of work time OR at least 1 break was scheduled
    public var hasEnoughScreenTime: Bool {
        workTimeSeconds >= 900 || totalBreaksScheduled > 0
    }

    /// Itemized penalty points:
    /// - Skipped Break during break prompt: -5 points
    /// - Advance Skip before break prompt: -4 points (Iris standard)
    /// - Snooze: -2 points (first snooze of the day is forgiven)
    /// - Continuous Overtime: -2 points per 15 min continuous stretch past schedule
    public var totalPenaltyPoints: Double {
        let skipPenalty = Double(breaksSkipped) * 5.0
        let advanceSkipPenalty = Double(advanceSkips) * 4.0
        let snoozePenalty = Double(max(0, breaksSnoozed - 1)) * 2.0
        let overtimePenalty = Double(overtimeIntervalsCount) * 2.0
        return skipPenalty + advanceSkipPenalty + snoozePenalty + overtimePenalty
    }

    /// Bonus points earned for discipline and wellness micro-habits
    public var totalBonusPoints: Double {
        let completionBonus = Double(breaksCompleted) * 3.0
        let wellnessBonus = Double(wellnessCompleted) * 1.0
        return completionBonus + wellnessBonus
    }

    /// Screen Score from 0 to 100 based on standard 100 base, penalties, and recovery credits
    public var eyeScore: Int {
        guard hasEnoughScreenTime else { return 0 }
        let raw = 100.0 - totalPenaltyPoints + totalBonusPoints
        return max(0, min(100, Int(raw.rounded())))
    }

    /// Break Compliance Percentage (0.0 to 1.0)
    public var breakComplianceRatio: Double {
        guard totalBreaksScheduled > 0 else { return 1.0 }
        let taken = Double(breaksCompleted)
        let total = Double(totalBreaksScheduled)
        return min(1.0, max(0.0, taken / total))
    }

    /// Wellness Micro-habits Completion Ratio (0.0 to 1.0, daily target = 8)
    public var wellnessRatio: Double {
        let target = 8.0
        return min(1.0, max(0.0, Double(wellnessCompleted) / target))
    }

    /// Health Index classification based on the Screen Score
    public var indexLevel: ScreenScoreIndex {
        guard hasEnoughScreenTime else { return .notEnoughData }
        let score = eyeScore
        if score >= 90 { return .optimal }
        if score >= 75 { return .balanced }
        if score >= 60 { return .moderate }
        return .fatigued
    }

    public var formattedWorkTime: String {
        let totalMinutes = Int(workTimeSeconds / 60)
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }
}

// MARK: - Stats Manager Service
public final class StatsManager: ObservableObject {
    public static let shared = StatsManager()

    @Published public private(set) var todayStats: DailyStats
    @Published public private(set) var snoozesUsedToday: Int = 0

    private let defaults = UserDefaults.standard
    private let statsKey = "iris_daily_stats_v2"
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

        // Periodically flush dirty stats to disk every 30 seconds
        autoSaveTimer = Timer.publish(every: 30.0, on: .main, in: .common)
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
        todayStats.continuousWorkSeconds = 0 // Reset continuous work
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

    public func recordAdvanceSkip() {
        verifyDate()
        todayStats.advanceSkips += 1
        saveImmediate()
    }

    public func recordWellnessCompleted() {
        verifyDate()
        todayStats.wellnessCompleted += 1
        saveImmediate()
    }

    public func recordOvertimeInterval() {
        verifyDate()
        todayStats.overtimeIntervalsCount += 1
        saveImmediate()
    }

    public func addWorkTime(seconds: TimeInterval) {
        verifyDate()
        todayStats.workTimeSeconds += seconds
        todayStats.continuousWorkSeconds += seconds

        if todayStats.continuousWorkSeconds > todayStats.longestContinuousWorkSeconds {
            todayStats.longestContinuousWorkSeconds = todayStats.continuousWorkSeconds
        }

        // Check for continuous overtime beyond 45 minutes (2700s) without resting
        if todayStats.continuousWorkSeconds >= 2700 && Int(todayStats.continuousWorkSeconds) % 900 == 0 {
            todayStats.overtimeIntervalsCount += 1
        }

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

    public func resetStatsForTesting() {
        todayStats = DailyStats(dateString: Self.todayKey())
        snoozesUsedToday = 0
        saveImmediate()
    }
}
