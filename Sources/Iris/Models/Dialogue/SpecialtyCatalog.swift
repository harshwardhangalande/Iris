import SwiftUI

// MARK: - 5 Wellness Specialty Domains (One Per Companion)
public enum SpecialtyDomain: String, Codable, CaseIterable, Identifiable, Sendable {
    case eyeCare = "eye_care"
    case movement = "movement"
    case postureCalm = "posture_calm"
    case hydrationFuel = "hydration_fuel"
    case restReset = "rest_reset"

    public var id: String { rawValue }

    public var specialist: MascotCharacter {
        switch self {
        case .eyeCare: return .ollie
        case .movement: return .pip
        case .postureCalm: return .koa
        case .hydrationFuel: return .barnaby
        case .restReset: return .finley
        }
    }

    public static func forCharacter(_ character: MascotCharacter) -> SpecialtyDomain {
        switch character {
        case .ollie: return .eyeCare
        case .pip: return .movement
        case .koa: return .postureCalm
        case .barnaby: return .hydrationFuel
        case .finley: return .restReset
        }
    }

    public static func forPopupKind(_ kind: String, date: Date = Date()) -> SpecialtyDomain {
        switch kind {
        case "blink": return .eyeCare
        case "stretch": return .movement
        case "posture": return .postureCalm
        case "water": return .hydrationFuel
        case "breath":
            let bucket = DialogueTimeBucket.current(date: date, calendar: POSIXDateFormatters.gregorianCalendar)
            return bucket == .lateNightOwl ? .restReset : .postureCalm
        default:
            return .eyeCare
        }
    }

    public var title: String {
        switch self {
        case .eyeCare: return "Eye Care"
        case .movement: return "Movement & Stretching"
        case .postureCalm: return "Posture & Calm"
        case .hydrationFuel: return "Hydration & Fuel"
        case .restReset: return "Rest & Reset"
        }
    }

    public var shortLabel: String {
        switch self {
        case .eyeCare: return "Eye Care"
        case .movement: return "Movement"
        case .postureCalm: return "Posture"
        case .hydrationFuel: return "Hydration"
        case .restReset: return "Rest & Reset"
        }
    }

    public var iconName: String {
        switch self {
        case .eyeCare: return "eye.fill"
        case .movement: return "figure.stand"
        case .postureCalm: return "figure.seated.side"
        case .hydrationFuel: return "drop.fill"
        case .restReset: return "moon.stars.fill"
        }
    }

    public var specialEmoteKind: String {
        "specialty_\(specialist.rawValue)"
    }

    public var specialEmoteTitle: String {
        switch self {
        case .eyeCare: return "20-20-20 Horizon Sweep"
        case .movement: return "Frog Sky-Reach Sprint"
        case .postureCalm: return "Calm Branch Uncurl"
        case .hydrationFuel: return "Meadow Hydration Toast"
        case .restReset: return "Twilight Pebble Float"
        }
    }

    public func badgeTitle(forTier tier: Int) -> String {
        switch self {
        case .eyeCare:
            switch tier {
            case 4...: return "Vision Mentor"
            case 3: return "20-20-20 Warden"
            case 2: return "Optics Steward"
            default: return "Eye Care Specialist"
            }
        case .movement:
            switch tier {
            case 4...: return "Stretch Captain"
            case 3: return "Desk Mover"
            case 2: return "Stretch Keeper"
            default: return "Movement Specialist"
            }
        case .postureCalm:
            switch tier {
            case 4...: return "Master of Calm"
            case 3: return "Posture Keeper"
            case 2: return "Stillness Steward"
            default: return "Posture Specialist"
            }
        case .hydrationFuel:
            switch tier {
            case 4...: return "Meadow Quartermaster"
            case 3: return "Meal Pace Herald"
            case 2: return "Spring Keeper"
            default: return "Hydration & Fuel"
            }
        case .restReset:
            switch tier {
            case 4...: return "Lantern Keeper"
            case 3: return "Twilight Warden"
            case 2: return "Drift Steward"
            default: return "Rest & Reset"
            }
        }
    }
}

public extension MascotCharacter {
    var specialty: SpecialtyDomain {
        SpecialtyDomain.forCharacter(self)
    }
}

// MARK: - Structured Specialty Tip (Used for Tip of the Day + Unlockable Tips)
public struct SpecialtyTip: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let category: String
    public let text: String
    public let factKey: String
    public let tone: DialogueTone
    public let minMasteryTier: Int
    public let isExclusive: Bool

    public init(
        id: String,
        category: String,
        text: String,
        factKey: String,
        tone: DialogueTone = .gentle,
        minMasteryTier: Int = 1,
        isExclusive: Bool = true
    ) {
        self.id = id
        self.category = category
        self.text = text
        self.factKey = factKey
        self.tone = tone
        self.minMasteryTier = minMasteryTier
        self.isExclusive = isExclusive
    }
}

// MARK: - Read-Only PlannedBreak -> Specialty Matcher
public enum PlannedBreakSpecialtyMatcher {
    public static func domain(forPlannedBreakTitle title: String) -> SpecialtyDomain? {
        let lower = title.lowercased()
        if lower.contains("lunch") || lower.contains("dinner") || lower.contains("breakfast") || lower.contains("meal") || lower.contains("snack") || lower.contains("water") {
            return .hydrationFuel
        }
        if lower.contains("gym") || lower.contains("walk") || lower.contains("stretch") || lower.contains("run") || lower.contains("yoga") || lower.contains("move") {
            return .movement
        }
        if lower.contains("wind down") || lower.contains("sleep") || lower.contains("shutdown") || lower.contains("rest") || lower.contains("unplug") {
            return .restReset
        }
        if lower.contains("posture") || lower.contains("breath") || lower.contains("medit") {
            return .postureCalm
        }
        return nil
    }
}

// MARK: - Per-Specialty Local Mastery Store (Never Impacts Score, Streak, or Points)
public final class SpecialtyMasteryStore: ObservableObject {
    public static let shared = SpecialtyMasteryStore()

    @Published public private(set) var counts: [SpecialtyDomain: Int]

    private let defaults: UserDefaults
    private let storageKey = "iris_specialty_mastery_v1"
    private let lock = NSLock()
    private var backedCounts: [SpecialtyDomain: Int]

    public static let tierThresholds: [Int] = [0, 5, 20, 50]

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = (defaults.dictionary(forKey: storageKey) as? [String: Int]) ?? [:]
        var loaded: [SpecialtyDomain: Int] = [:]
        for domain in SpecialtyDomain.allCases {
            loaded[domain] = max(0, raw[domain.rawValue] ?? 0)
        }
        self.backedCounts = loaded
        self.counts = loaded
    }

    public static func tier(forCount count: Int) -> Int {
        switch count {
        case 50...: return 4
        case 20..<50: return 3
        case 5..<20: return 2
        default: return 1
        }
    }

    public static func nextTarget(forCount count: Int) -> Int? {
        for threshold in tierThresholds where threshold > count {
            return threshold
        }
        return nil
    }

    public func count(for domain: SpecialtyDomain) -> Int {
        lock.lock()
        let value = backedCounts[domain] ?? 0
        lock.unlock()
        return value
    }

    public func tier(for domain: SpecialtyDomain) -> Int {
        Self.tier(forCount: count(for: domain))
    }

    public func snapshotRawCounts() -> [SpecialtyDomain: Int] {
        lock.lock()
        let copy = backedCounts
        lock.unlock()
        return copy
    }

    public func recordCompletion(domain: SpecialtyDomain) {
        lock.lock()
        backedCounts[domain] = (backedCounts[domain] ?? 0) + 1
        let updated = backedCounts
        let encoded = Dictionary(uniqueKeysWithValues: updated.map { ($0.key.rawValue, $0.value) })
        lock.unlock()

        defaults.set(encoded, forKey: storageKey)
        if Thread.isMainThread {
            counts = updated
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.lock.lock()
                let latest = self.backedCounts
                self.lock.unlock()
                self.counts = latest
            }
        }
    }

    public func recordWellnessCompletion(kind: String, date: Date = Date()) {
        recordCompletion(domain: SpecialtyDomain.forPopupKind(kind, date: date))
    }

    public func recordBreakCompletion(type: BreakType, date: Date = Date()) {
        switch type {
        case .shortBreak:
            recordCompletion(domain: .eyeCare)
        case .longBreak:
            recordCompletion(domain: .movement)
        case .custom(_, let title):
            if let domain = PlannedBreakSpecialtyMatcher.domain(forPlannedBreakTitle: title) {
                recordCompletion(domain: domain)
                return
            }
            recordCompletion(domain: .restReset)
        }

        let bucket = DialogueTimeBucket.current(date: date, calendar: POSIXDateFormatters.gregorianCalendar)
        if bucket == .lateNightOwl || bucket == .eveningWindDown {
            recordCompletion(domain: .restReset)
        }
    }

    public func resetAll() {
        var zeroed: [SpecialtyDomain: Int] = [:]
        for d in SpecialtyDomain.allCases { zeroed[d] = 0 }
        lock.lock()
        backedCounts = zeroed
        lock.unlock()
        defaults.removeObject(forKey: storageKey)
        if Thread.isMainThread {
            counts = zeroed
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.counts = zeroed
            }
        }
    }
}
