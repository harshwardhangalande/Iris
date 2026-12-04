import AppKit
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
            return PlayfulColor.primary
        case .balanced:
            return PlayfulColor.skyBlue
        case .moderate:
            return PlayfulColor.secondary
        case .fatigued:
            return PlayfulColor.softAlert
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
    /// Running unrecovered penalty balance updated chronologically so prior bonuses
    /// never bank an unpenalized surplus above 100 to erase future skips.
    public var trackedPenaltyPoints: Double? = nil

    public init(dateString: String) {
        self.dateString = dateString
    }

    // MARK: - Metric Calculations & Penalty Algorithms
    public var totalBreaksScheduled: Int {
        breaksCompleted + breaksSnoozed + breaksSkipped + advanceSkips
    }

    /// True if user has accumulated at least 15 minutes (900s) of screen work time or recorded a break event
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

    /// Bonus points earned for discipline and wellness micro-habits (used as recovery credits)
    public var totalBonusPoints: Double {
        let completionBonus = Double(breaksCompleted) * 3.0
        let cappedWellness = Double(min(wellnessCompleted, 8)) * 1.0
        return completionBonus + cappedWellness
    }

    /// Fallback penalty for legacy or directly-constructed stats without chronological tracking.
    /// Untracked recovery credits can offset at most half of recorded penalties so skips are never wiped to 100%.
    private var untrackedFallbackPenaltyPoints: Double {
        let rawPenalty = totalPenaltyPoints
        guard rawPenalty > 0 else { return 0.0 }
        let cappedOffset = min(totalBonusPoints, rawPenalty * 0.5)
        return max(0.0, rawPenalty - cappedOffset)
    }

    private mutating func ensureTrackedPenaltyInitialized() {
        if trackedPenaltyPoints == nil {
            trackedPenaltyPoints = untrackedFallbackPenaltyPoints
        }
    }

    public mutating func applyBreakCompleted() {
        ensureTrackedPenaltyInitialized()
        breaksCompleted += 1
        continuousWorkSeconds = 0
        trackedPenaltyPoints = max(0.0, (trackedPenaltyPoints ?? 0.0) - 3.0)
    }

    public mutating func applyBreakSnoozed() {
        ensureTrackedPenaltyInitialized()
        breaksSnoozed += 1
        if breaksSnoozed > 1 {
            trackedPenaltyPoints = min(100.0, (trackedPenaltyPoints ?? 0.0) + 2.0)
        }
    }

    public mutating func applyBreakSkipped() {
        ensureTrackedPenaltyInitialized()
        breaksSkipped += 1
        trackedPenaltyPoints = min(100.0, (trackedPenaltyPoints ?? 0.0) + 5.0)
    }

    public mutating func applyAdvanceSkip() {
        ensureTrackedPenaltyInitialized()
        advanceSkips += 1
        trackedPenaltyPoints = min(100.0, (trackedPenaltyPoints ?? 0.0) + 4.0)
    }

    public mutating func applyOvertimeInterval() {
        ensureTrackedPenaltyInitialized()
        overtimeIntervalsCount += 1
        trackedPenaltyPoints = min(100.0, (trackedPenaltyPoints ?? 0.0) + 2.0)
    }

    public mutating func applyWellnessCompleted() {
        ensureTrackedPenaltyInitialized()
        wellnessCompleted += 1
        if wellnessCompleted <= 8 {
            trackedPenaltyPoints = max(0.0, (trackedPenaltyPoints ?? 0.0) - 1.0)
        }
    }

    /// Screen Score from 0 to 100 based on standard 100 base, penalties, and bounded recovery credits
    public var eyeScore: Int {
        guard hasEnoughScreenTime else { return 0 }
        // Recovery credits only restore points below 100 and cannot bank an unpenalized surplus.
        let netPenalty = min(100.0, max(0.0, trackedPenaltyPoints ?? untrackedFallbackPenaltyPoints))
        let raw = 100.0 - netPenalty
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

// MARK: - Overall Stats Report Model
public struct OverallStatsReport: Equatable {
    public var totalDaysTracked: Int
    public var totalScreenTimeSeconds: TimeInterval
    public var totalBreaksCompleted: Int
    public var totalBreaksSnoozed: Int
    public var totalBreaksSkipped: Int
    public var totalAdvanceSkips: Int
    public var totalWellnessCompleted: Int
    public var overallScore: Int
    public var overallIndexLevel: ScreenScoreIndex
    public var breakComplianceRatio: Double
    public var wellnessRatio: Double

    public var totalBreaksScheduled: Int {
        totalBreaksCompleted + totalBreaksSnoozed + totalBreaksSkipped + totalAdvanceSkips
    }

    public var formattedTotalWorkTime: String {
        let totalMinutes = Int(totalScreenTimeSeconds / 60)
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }

    public var averageDailyScreenTime: String {
        guard totalDaysTracked > 0 else { return "0m" }
        let avgSeconds = totalScreenTimeSeconds / Double(totalDaysTracked)
        let totalMinutes = Int(avgSeconds / 60)
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m / day"
        } else {
            return "\(mins)m / day"
        }
    }
}

// MARK: - Monthly Stats Report Model
public struct MonthStatsReport: Identifiable, Equatable {
    public var id: String { "\(year)-\(String(format: "%02d", month))" }
    public var year: Int
    public var month: Int
    public var monthTitle: String // e.g. "November 2026"
    public var totalScreenTimeSeconds: TimeInterval
    public var totalBreaksCompleted: Int
    public var totalBreaksSnoozed: Int
    public var totalBreaksSkipped: Int
    public var totalAdvanceSkips: Int
    public var totalWellnessCompleted: Int
    public var activeDaysCount: Int
    public var daysInMonth: Int
    public var dailyStats: [DailyStats]
    public var averageEyeScore: Int
    public var overallIndexLevel: ScreenScoreIndex
    public var averageBreakComplianceRatio: Double
    public var averageWellnessRatio: Double

    public var totalBreaksScheduled: Int {
        totalBreaksCompleted + totalBreaksSnoozed + totalBreaksSkipped + totalAdvanceSkips
    }

    public var formattedTotalWorkTime: String {
        let totalMinutes = Int(totalScreenTimeSeconds / 60)
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }

    public var formattedAvgDailyWorkTime: String {
        guard activeDaysCount > 0 else { return "0m" }
        let avgSeconds = totalScreenTimeSeconds / Double(activeDaysCount)
        let totalMinutes = Int(avgSeconds / 60)
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m / day"
        } else {
            return "\(mins)m / day"
        }
    }
}

// MARK: - 4-Node Daily Wellness Constellation Pillars (Zeigarnik Closure)
public enum WellnessPillar: String, CaseIterable, Codable, Identifiable {
    case eyes = "eyes"
    case water = "water"
    case posture = "posture"
    case move = "move"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .eyes: return "Eyes"
        case .water: return "Water"
        case .posture: return "Posture"
        case .move: return "Move"
        }
    }

    public var iconName: String {
        switch self {
        case .eyes: return "eye.fill"
        case .water: return "drop.fill"
        case .posture: return "figure.seated.side"
        case .move: return "wind"
        }
    }

    public var accentColor: Color {
        switch self {
        case .eyes: return PlayfulColor.primary
        case .water: return PlayfulColor.skyBlue
        case .posture: return PlayfulColor.secondary
        case .move: return PlayfulColor.grape
        }
    }

    public static func from(reminderKind: String) -> WellnessPillar {
        switch reminderKind {
        case "water": return .water
        case "posture": return .posture
        case "blink": return .eyes
        case "stretch", "breath": return .move
        default: return .eyes
        }
    }
}

// MARK: - Stats Manager Service
public final class StatsManager: ObservableObject {
    public static let shared = StatsManager()

    @Published public private(set) var todayStats: DailyStats
    @Published public private(set) var snoozesUsedToday: Int = 0
    @Published public private(set) var recordedDates: [String] = []
    @Published public private(set) var completedPillarsToday: Set<WellnessPillar> = []
    @Published public private(set) var restShieldsCount: Int = 1
    @Published public private(set) var shieldedDates: Set<String> = []
    @Published public private(set) var lastShieldNotice: String? = nil

    public let maxRestShields: Int = 2

    private let defaults: UserDefaults
    private let statsKey = "iris_daily_stats_v2"
    private let allDatesKey = "iris_recorded_dates_v1"
    private let pillarsKeyPrefix = "iris_daily_pillars_v1"
    private let shieldsCountKey = "iris_restShieldsCount_v1"
    private let shieldedDatesKey = "iris_shieldedDates_v1"
    private let shieldMilestoneKey = "iris_lastShieldMilestone_v1"
    private var isDirty = false
    private var autoSaveTimer: AnyCancellable?
    private var historicalCache: [String: DailyStats] = [:]
    private var cachedHistoricalActionsCount: Int?
    private var cachedConsecutiveProtectedBeforeToday: Int?

    public static func dateKey(for date: Date) -> String {
        POSIXDateFormatters.yyyyMMdd.string(from: date)
    }

    private static func todayKey() -> String {
        POSIXDateFormatters.yyyyMMdd.string(from: Date())
    }

    private func invalidateHistoricalCache() {
        historicalCache.removeAll()
        cachedHistoricalActionsCount = nil
        cachedConsecutiveProtectedBeforeToday = nil
    }

    private func decodedStats(forKey key: String) -> DailyStats {
        if key == todayStats.dateString {
            return todayStats
        }
        if let cached = historicalCache[key] {
            return cached
        }
        if let data = defaults.data(forKey: "\(statsKey)_\(key)"),
           let loaded = try? JSONDecoder().decode(DailyStats.self, from: data) {
            historicalCache[key] = loaded
            return loaded
        }
        let empty = DailyStats(dateString: key)
        historicalCache[key] = empty
        return empty
    }

    internal convenience init() {
        self.init(defaults: .standard)
    }

    internal init(defaults: UserDefaults) {
        self.defaults = defaults
        let key = Self.todayKey()
        if let data = defaults.data(forKey: "\(statsKey)_\(key)"),
           let stats = try? JSONDecoder().decode(DailyStats.self, from: data) {
            self.todayStats = stats
            self.snoozesUsedToday = stats.breaksSnoozed
        } else {
            self.todayStats = DailyStats(dateString: key)
            self.snoozesUsedToday = 0
        }

        // Auto-index recorded dates from UserDefaults
        var dateSet = Set<String>(defaults.stringArray(forKey: allDatesKey) ?? [])
        for k in defaults.dictionaryRepresentation().keys {
            if k.hasPrefix("\(statsKey)_") {
                let suffix = String(k.dropFirst("\(statsKey)_".count))
                if !suffix.isEmpty { dateSet.insert(suffix) }
            }
        }
        dateSet.insert(key)
        self.recordedDates = dateSet.sorted(by: >)
        defaults.set(self.recordedDates, forKey: allDatesKey)

        // Load today's 4-node wellness constellation pillars
        if let rawPillars = defaults.stringArray(forKey: "\(pillarsKeyPrefix)_\(key)") {
            self.completedPillarsToday = Set(rawPillars.compactMap { WellnessPillar(rawValue: $0) })
        }

        // Load Rest Shields (Duolingo-inspired Streak Freeze, start with 1 free shield, max 2)
        if defaults.object(forKey: shieldsCountKey) != nil {
            self.restShieldsCount = max(0, min(maxRestShields, defaults.integer(forKey: shieldsCountKey)))
        } else {
            self.restShieldsCount = 1
            defaults.set(1, forKey: shieldsCountKey)
        }
        self.shieldedDates = Set(defaults.stringArray(forKey: shieldedDatesKey) ?? [])

        // Periodically flush dirty stats to disk every 30 seconds
        autoSaveTimer = Timer.publish(every: 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.flushIfDirty()
            }

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.flushIfDirty()
        }

        evaluateRestShieldRecoveryIfNeeded()
    }

    public func stats(for offset: Int) -> DailyStats {
        if offset == 0 { return todayStats }
        let targetDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let key = Self.dateKey(for: targetDate)
        return decodedStats(forKey: key)
    }

    public func recordBreakCompleted() {
        verifyDate()
        todayStats.applyBreakCompleted()
        completedPillarsToday.insert(.eyes)
        saveTodayPillars()
        evaluateEarnedShieldReward()
        saveImmediate()
    }

    public func recordBreakSnoozed() {
        verifyDate()
        todayStats.applyBreakSnoozed()
        snoozesUsedToday += 1
        saveImmediate()
    }

    public func recordBreakSkipped() {
        verifyDate()
        todayStats.applyBreakSkipped()
        saveImmediate()
    }

    public func recordAdvanceSkip() {
        verifyDate()
        todayStats.applyAdvanceSkip()
        saveImmediate()
    }

    public func recordWellnessCompleted(kind: String? = nil) {
        verifyDate()
        todayStats.applyWellnessCompleted()
        if let kind = kind {
            completedPillarsToday.insert(WellnessPillar.from(reminderKind: kind))
            saveTodayPillars()
        }
        saveImmediate()
    }

    public func markPillarCompleted(_ pillar: WellnessPillar) {
        verifyDate()
        if !completedPillarsToday.contains(pillar) {
            completedPillarsToday.insert(pillar)
            todayStats.applyWellnessCompleted()
            saveTodayPillars()
            saveImmediate()
        }
    }

    private func saveTodayPillars() {
        defaults.set(completedPillarsToday.map(\.rawValue), forKey: "\(pillarsKeyPrefix)_\(todayStats.dateString)")
    }

    public func dismissShieldNotice() {
        lastShieldNotice = nil
    }

    private func evaluateEarnedShieldReward() {
        let activeDays = allRecordedStats().filter { $0.breaksCompleted > 0 }.count
        let lastMilestone = defaults.integer(forKey: shieldMilestoneKey)
        let earnedMilestone = (activeDays / 5) * 5
        if earnedMilestone >= 5 && earnedMilestone > lastMilestone {
            defaults.set(earnedMilestone, forKey: shieldMilestoneKey)
            if restShieldsCount < maxRestShields {
                restShieldsCount += 1
                defaults.set(restShieldsCount, forKey: shieldsCountKey)
                AudioPlayerService.shared.playShieldSaved()
                lastShieldNotice = "Earned a Rest Shield! (\(restShieldsCount)/\(maxRestShields) ready)"
            }
        }
    }

    private func evaluateRestShieldRecoveryIfNeeded() {
        let yesterdayDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        let dayBeforeDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: -2, to: Date()) ?? Date()
        let yesterdayKey = Self.dateKey(for: yesterdayDate)
        let yesterdayStats = stats(for: -1)
        let dayBeforeStats = stats(for: -2)

        guard todayStats.breaksCompleted == 0,
              yesterdayStats.breaksCompleted == 0,
              !shieldedDates.contains(yesterdayKey),
              (dayBeforeStats.breaksCompleted > 0 || shieldedDates.contains(Self.dateKey(for: dayBeforeDate))) else {
            return
        }

        if AppSettings.shared.isCrunchPauseEnabled {
            shieldedDates.insert(yesterdayKey)
            defaults.set(Array(shieldedDates), forKey: shieldedDatesKey)
            invalidateHistoricalCache()
            lastShieldNotice = "Crunch Pause protected your streak"
        } else if restShieldsCount > 0 {
            restShieldsCount -= 1
            defaults.set(restShieldsCount, forKey: shieldsCountKey)
            shieldedDates.insert(yesterdayKey)
            defaults.set(Array(shieldedDates), forKey: shieldedDatesKey)
            invalidateHistoricalCache()
            let savedStreak = currentStreakDays
            if savedStreak > 0 {
                lastShieldNotice = ContextualCopyEngine.shared.restShieldNotice(
                    streakDays: savedStreak
                )
            }
        }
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
            todayStats.applyOvertimeInterval()
        }

        isDirty = true
    }

    public var remainingSnoozesToday: Int {
        max(0, AppSettings.shared.dailySnoozeLimit - snoozesUsedToday)
    }

    // MARK: - Playful Gamification: Streaks, Rest Shields & Daily Goals
    private func isDayProtected(offset: Int) -> Bool {
        let targetDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let key = Self.dateKey(for: targetDate)
        let st = stats(for: offset)
        return st.breaksCompleted > 0 || shieldedDates.contains(key)
    }

    private func computeConsecutiveProtectedBeforeToday() -> Int {
        var streak = 0
        for offset in stride(from: -1, through: -365, by: -1) {
            if isDayProtected(offset: offset) {
                streak += 1
            } else {
                break
            }
        }
        cachedConsecutiveProtectedBeforeToday = streak
        return streak
    }

    public var currentStreakDays: Int {
        let beforeToday = cachedConsecutiveProtectedBeforeToday ?? computeConsecutiveProtectedBeforeToday()
        return todayStats.breaksCompleted > 0 ? (1 + beforeToday) : beforeToday
    }

    private func computeHistoricalActionsCount() -> Int {
        let todayKey = todayStats.dateString
        var total = 0
        for dateStr in recordedDates where dateStr != todayKey {
            let st = decodedStats(forKey: dateStr)
            total += st.breaksCompleted + st.wellnessCompleted
        }
        cachedHistoricalActionsCount = total
        return total
    }

    public var lifetimeRestActionsCount: Int {
        let historical = cachedHistoricalActionsCount ?? computeHistoricalActionsCount()
        return historical + todayStats.breaksCompleted + todayStats.wellnessCompleted
    }

    public var currentIdentityRank: IrisIdentityRank {
        IrisIdentityRank.forLifetimeActions(lifetimeRestActionsCount)
    }

    public var todayContinuousWorkMinutes: Int {
        Int(todayStats.continuousWorkSeconds / 60.0)
    }

    public var didSkipBreakYesterday: Bool {
        stats(for: -1).breaksSkipped > 0
    }

    /// Number of calendar days since the most recent active recorded day prior to today (0 if active yesterday or no history).
    public var daysSinceLastActiveDay: Int {
        let calendar = POSIXDateFormatters.gregorianCalendar
        let todayStart = calendar.startOfDay(for: Date())
        let todayStr = todayStats.dateString
        for dateStr in recordedDates where dateStr != todayStr {
            let dayStats = decodedStats(forKey: dateStr)
            guard dayStats.workTimeSeconds > 0 || dayStats.breaksCompleted > 0 || dayStats.wellnessCompleted > 0 else {
                continue
            }
            if let parsed = POSIXDateFormatters.yyyyMMdd.date(from: dateStr) {
                let pastStart = calendar.startOfDay(for: parsed)
                let diff = calendar.dateComponents([.day], from: pastStart, to: todayStart).day ?? 0
                return max(0, diff - 1)
            }
        }
        return 0
    }

    public var dailyBreakGoalProgress: Double {
        let goal = max(1, AppSettings.shared.dailyBreakGoal)
        return min(1.0, Double(todayStats.breaksCompleted) / Double(goal))
    }

    public var isDailyGoalAchieved: Bool {
        todayStats.breaksCompleted >= AppSettings.shared.dailyBreakGoal
    }

    private func verifyDate() {
        let key = Self.todayKey()
        if todayStats.dateString != key {
            flushIfDirty()
            invalidateHistoricalCache()
            todayStats = DailyStats(dateString: key)
            snoozesUsedToday = 0
            completedPillarsToday = []
            evaluateRestShieldRecoveryIfNeeded()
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
        if !recordedDates.contains(key) {
            recordedDates.append(key)
            recordedDates.sort(by: >)
            defaults.set(recordedDates, forKey: allDatesKey)
        }
    }

    public func allRecordedStats() -> [DailyStats] {
        var list: [DailyStats] = []
        let todayKey = todayStats.dateString
        for dateStr in recordedDates {
            if dateStr == todayKey {
                list.append(todayStats)
            } else {
                let loaded = decodedStats(forKey: dateStr)
                if loaded.workTimeSeconds > 0 || loaded.totalBreaksScheduled > 0 || loaded.wellnessCompleted > 0 {
                    list.append(loaded)
                }
            }
        }
        if !list.contains(where: { $0.dateString == todayKey }) {
            list.append(todayStats)
        }
        return list.sorted { $0.dateString < $1.dateString }
    }

    public func overallReport() -> OverallStatsReport {
        let statsList = allRecordedStats()
        var totalWorkTime: TimeInterval = 0
        var totalCompleted = 0
        var totalSnoozed = 0
        var totalSkipped = 0
        var totalAdvance = 0
        var totalWellness = 0
        var scores: [Int] = []
        var complianceRatios: [Double] = []
        var wellnessRatios: [Double] = []

        for st in statsList {
            totalWorkTime += st.workTimeSeconds
            totalCompleted += st.breaksCompleted
            totalSnoozed += st.breaksSnoozed
            totalSkipped += st.breaksSkipped
            totalAdvance += st.advanceSkips
            totalWellness += st.wellnessCompleted

            if st.hasEnoughScreenTime {
                scores.append(st.eyeScore)
                complianceRatios.append(st.breakComplianceRatio)
                wellnessRatios.append(st.wellnessRatio)
            }
        }

        if scores.isEmpty && todayStats.hasEnoughScreenTime {
            scores.append(todayStats.eyeScore)
            complianceRatios.append(todayStats.breakComplianceRatio)
            wellnessRatios.append(todayStats.wellnessRatio)
        }

        let avgScore: Int
        let avgCompliance: Double
        let avgWellness: Double
        let overallIndex: ScreenScoreIndex

        if scores.isEmpty {
            avgScore = 0
            avgCompliance = 0.0
            avgWellness = 0.0
            overallIndex = .notEnoughData
        } else {
            avgScore = Int(Double(scores.reduce(0, +)) / Double(scores.count))
            avgCompliance = complianceRatios.reduce(0.0, +) / Double(complianceRatios.count)
            avgWellness = wellnessRatios.reduce(0.0, +) / Double(wellnessRatios.count)
            if avgScore >= 90 { overallIndex = .optimal }
            else if avgScore >= 75 { overallIndex = .balanced }
            else if avgScore >= 60 { overallIndex = .moderate }
            else { overallIndex = .fatigued }
        }

        let activeDays = statsList.filter { $0.workTimeSeconds > 0 || $0.totalBreaksScheduled > 0 }.count

        return OverallStatsReport(
            totalDaysTracked: activeDays,
            totalScreenTimeSeconds: totalWorkTime,
            totalBreaksCompleted: totalCompleted,
            totalBreaksSnoozed: totalSnoozed,
            totalBreaksSkipped: totalSkipped,
            totalAdvanceSkips: totalAdvance,
            totalWellnessCompleted: totalWellness,
            overallScore: avgScore,
            overallIndexLevel: overallIndex,
            breakComplianceRatio: avgCompliance,
            wellnessRatio: avgWellness
        )
    }

    public func monthlyReport(for date: Date = Date()) -> MonthStatsReport {
        let calendar = POSIXDateFormatters.gregorianCalendar
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)

        let monthFormatter = DateFormatter()
        monthFormatter.dateFormat = "LLLL yyyy"
        let monthTitle = monthFormatter.string(from: date)

        let range = calendar.range(of: .day, in: .month, for: date) ?? 1..<31
        let daysInMonth = range.count

        let prefix = String(format: "%04d-%02d", year, month)

        var monthStats: [DailyStats] = []
        var totalWorkTime: TimeInterval = 0
        var totalCompleted = 0
        var totalSnoozed = 0
        var totalSkipped = 0
        var totalAdvance = 0
        var totalWellness = 0
        var scores: [Int] = []
        var complianceRatios: [Double] = []
        var wellnessRatios: [Double] = []

        for day in 1...daysInMonth {
            let dayKey = String(format: "%04d-%02d-%02d", year, month, day)
            let dayStat = decodedStats(forKey: dayKey)
            monthStats.append(dayStat)

            if dayStat.workTimeSeconds > 0 || dayStat.totalBreaksScheduled > 0 {
                totalWorkTime += dayStat.workTimeSeconds
                totalCompleted += dayStat.breaksCompleted
                totalSnoozed += dayStat.breaksSnoozed
                totalSkipped += dayStat.breaksSkipped
                totalAdvance += dayStat.advanceSkips
                totalWellness += dayStat.wellnessCompleted

                if dayStat.hasEnoughScreenTime {
                    scores.append(dayStat.eyeScore)
                    complianceRatios.append(dayStat.breakComplianceRatio)
                    wellnessRatios.append(dayStat.wellnessRatio)
                }
            }
        }

        let activeDays = monthStats.filter { $0.workTimeSeconds > 0 || $0.totalBreaksScheduled > 0 }.count

        let avgScore: Int
        let avgCompliance: Double
        let avgWellness: Double
        let overallIndex: ScreenScoreIndex

        if !scores.isEmpty {
            avgScore = Int(Double(scores.reduce(0, +)) / Double(scores.count))
            avgCompliance = complianceRatios.reduce(0.0, +) / Double(complianceRatios.count)
            avgWellness = wellnessRatios.reduce(0.0, +) / Double(wellnessRatios.count)
            if avgScore >= 90 { overallIndex = .optimal }
            else if avgScore >= 75 { overallIndex = .balanced }
            else if avgScore >= 60 { overallIndex = .moderate }
            else { overallIndex = .fatigued }
        } else if todayStats.dateString.hasPrefix(prefix) && todayStats.hasEnoughScreenTime {
            avgScore = todayStats.eyeScore
            avgCompliance = todayStats.breakComplianceRatio
            avgWellness = todayStats.wellnessRatio
            if avgScore >= 90 { overallIndex = .optimal }
            else if avgScore >= 75 { overallIndex = .balanced }
            else if avgScore >= 60 { overallIndex = .moderate }
            else { overallIndex = .fatigued }
        } else {
            avgScore = 0
            avgCompliance = 0.0
            avgWellness = 0.0
            overallIndex = .notEnoughData
        }

        return MonthStatsReport(
            year: year,
            month: month,
            monthTitle: monthTitle,
            totalScreenTimeSeconds: totalWorkTime,
            totalBreaksCompleted: totalCompleted,
            totalBreaksSnoozed: totalSnoozed,
            totalBreaksSkipped: totalSkipped,
            totalAdvanceSkips: totalAdvance,
            totalWellnessCompleted: totalWellness,
            activeDaysCount: activeDays,
            daysInMonth: daysInMonth,
            dailyStats: monthStats,
            averageEyeScore: avgScore,
            overallIndexLevel: overallIndex,
            averageBreakComplianceRatio: avgCompliance,
            averageWellnessRatio: avgWellness
        )
    }

    public func availableMonths() -> [Date] {
        var monthsSet = Set<String>()
        let currentMonthKey = String(Self.todayKey().prefix(7)) // YYYY-MM
        monthsSet.insert(currentMonthKey)

        for d in recordedDates {
            if d.count >= 7 {
                monthsSet.insert(String(d.prefix(7)))
            }
        }

        return monthsSet.compactMap { POSIXDateFormatters.yyyyMM.date(from: $0) }.sorted(by: >)
    }

    public func seedSampleMonthDataForTesting() {
        let calendar = POSIXDateFormatters.gregorianCalendar
        let now = Date()
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let dayToday = calendar.component(.day, from: now)

        for day in 1..<dayToday {
            let dayKey = String(format: "%04d-%02d-%02d", year, month, day)
            var st = DailyStats(dateString: dayKey)
            let isWeekend = (day % 7 == 0 || day % 7 == 6)
            if isWeekend {
                st.workTimeSeconds = Double((day * 37) % 3600 + 1800)
                for _ in 0..<2 { st.applyBreakCompleted() }
                for _ in 0..<3 { st.applyWellnessCompleted() }
            } else {
                st.workTimeSeconds = Double(18000 + ((day * 713) % 10800))
                let completedTarget = 12 + ((day * 3) % 8)
                let snoozedTarget = (day % 3)
                let wellnessTarget = 4 + (day % 5)
                for _ in 0..<completedTarget { st.applyBreakCompleted() }
                for _ in 0..<wellnessTarget { st.applyWellnessCompleted() }
                for _ in 0..<snoozedTarget { st.applyBreakSnoozed() }
                if day % 4 == 0 { st.applyBreakSkipped() }
                if day % 5 == 0 { st.applyAdvanceSkip() }
            }
            if let data = try? JSONEncoder().encode(st) {
                defaults.set(data, forKey: "\(statsKey)_\(dayKey)")
            }
            if !recordedDates.contains(dayKey) {
                recordedDates.append(dayKey)
            }
        }
        invalidateHistoricalCache()
        recordedDates.sort(by: >)
        defaults.set(recordedDates, forKey: allDatesKey)
        objectWillChange.send()
    }

    public func resetSpecificDayScore(offset: Int) {
        if offset == 0 {
            resetTodayStats()
            return
        }
        let targetDate = POSIXDateFormatters.gregorianCalendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let key = Self.dateKey(for: targetDate)
        resetSpecificDayScore(dateString: key)
    }

    public func resetSpecificDayScore(dateString: String) {
        if dateString == todayStats.dateString {
            resetTodayStats()
            return
        }
        defaults.removeObject(forKey: "\(statsKey)_\(dateString)")
        defaults.removeObject(forKey: "\(pillarsKeyPrefix)_\(dateString)")
        recordedDates.removeAll(where: { $0 == dateString })
        defaults.set(recordedDates, forKey: allDatesKey)
        invalidateHistoricalCache()
        objectWillChange.send()
    }

    public func resetTodayStats() {
        todayStats = DailyStats(dateString: Self.todayKey())
        snoozesUsedToday = 0
        completedPillarsToday = []
        saveTodayPillars()
        saveImmediate()
        objectWillChange.send()
    }

    public func resetAllStats() {
        for d in recordedDates {
            defaults.removeObject(forKey: "\(statsKey)_\(d)")
            defaults.removeObject(forKey: "\(pillarsKeyPrefix)_\(d)")
        }
        let todayKey = Self.todayKey()
        defaults.removeObject(forKey: "\(statsKey)_\(todayKey)")
        defaults.removeObject(forKey: "\(pillarsKeyPrefix)_\(todayKey)")
        defaults.removeObject(forKey: shieldedDatesKey)
        defaults.removeObject(forKey: shieldMilestoneKey)
        restShieldsCount = 1
        defaults.set(1, forKey: shieldsCountKey)
        shieldedDates = []
        lastShieldNotice = nil
        completedPillarsToday = []
        recordedDates = [todayKey]
        defaults.set(recordedDates, forKey: allDatesKey)
        invalidateHistoricalCache()
        todayStats = DailyStats(dateString: todayKey)
        snoozesUsedToday = 0
        saveImmediate()
        objectWillChange.send()
    }
}
