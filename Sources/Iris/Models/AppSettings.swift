import Foundation
import SwiftUI
import Combine

public final class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    // Keys
    private enum Keys {
        static let shortBreakInterval = "Iris_shortBreakInterval"
        static let shortBreakDuration = "Iris_shortBreakDuration"
        static let longBreakInterval = "Iris_longBreakInterval"
        static let longBreakDuration = "Iris_longBreakDuration"
        static let idleThreshold = "Iris_idleThreshold"
        static let discipline = "Iris_discipline"
        static let soundTheme = "Iris_soundTheme"
        static let soundEnabled = "Iris_soundEnabled"
        static let soundVolume = "Iris_soundVolume"
        static let ambientVisual = "Iris_ambientVisual"
        static let pauseOnScreenShare = "Iris_pauseOnScreenShare"
        static let pauseOnCameraMic = "Iris_pauseOnCameraMic"
        static let blinkReminderEnabled = "Iris_blinkReminderEnabled"
        static let blinkReminderInterval = "Iris_blinkReminderInterval"
        static let postureReminderEnabled = "Iris_postureReminderEnabled"
        static let postureReminderInterval = "Iris_postureReminderInterval"
        static let dailySnoozeLimit = "Iris_dailySnoozeLimit"
    }

    @Published public var shortBreakInterval: TimeInterval {
        didSet { defaults.set(shortBreakInterval, forKey: Keys.shortBreakInterval) }
    }

    @Published public var shortBreakDuration: TimeInterval {
        didSet { defaults.set(shortBreakDuration, forKey: Keys.shortBreakDuration) }
    }

    @Published public var longBreakInterval: TimeInterval {
        didSet { defaults.set(longBreakInterval, forKey: Keys.longBreakInterval) }
    }

    @Published public var longBreakDuration: TimeInterval {
        didSet { defaults.set(longBreakDuration, forKey: Keys.longBreakDuration) }
    }

    @Published public var idleThreshold: TimeInterval {
        didSet { defaults.set(idleThreshold, forKey: Keys.idleThreshold) }
    }

    @Published public var discipline: DisciplineLevel {
        didSet { defaults.set(discipline.rawValue, forKey: Keys.discipline) }
    }

    @Published public var soundTheme: String {
        didSet { defaults.set(soundTheme, forKey: Keys.soundTheme) }
    }

    @Published public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.soundEnabled) }
    }

    @Published public var soundVolume: Double {
        didSet { defaults.set(soundVolume, forKey: Keys.soundVolume) }
    }

    @Published public var ambientVisual: String {
        didSet { defaults.set(ambientVisual, forKey: Keys.ambientVisual) }
    }

    @Published public var pauseOnScreenShare: Bool {
        didSet { defaults.set(pauseOnScreenShare, forKey: Keys.pauseOnScreenShare) }
    }

    @Published public var pauseOnCameraMic: Bool {
        didSet { defaults.set(pauseOnCameraMic, forKey: Keys.pauseOnCameraMic) }
    }

    @Published public var blinkReminderEnabled: Bool {
        didSet { defaults.set(blinkReminderEnabled, forKey: Keys.blinkReminderEnabled) }
    }

    @Published public var blinkReminderInterval: TimeInterval {
        didSet { defaults.set(blinkReminderInterval, forKey: Keys.blinkReminderInterval) }
    }

    @Published public var postureReminderEnabled: Bool {
        didSet { defaults.set(postureReminderEnabled, forKey: Keys.postureReminderEnabled) }
    }

    @Published public var postureReminderInterval: TimeInterval {
        didSet { defaults.set(postureReminderInterval, forKey: Keys.postureReminderInterval) }
    }

    @Published public var dailySnoozeLimit: Int {
        didSet { defaults.set(dailySnoozeLimit, forKey: Keys.dailySnoozeLimit) }
    }

    private init() {
        let d = UserDefaults.standard
        
        self.shortBreakInterval = d.object(forKey: Keys.shortBreakInterval) != nil ? d.double(forKey: Keys.shortBreakInterval) : 20 * 60 // 20m
        self.shortBreakDuration = d.object(forKey: Keys.shortBreakDuration) != nil ? d.double(forKey: Keys.shortBreakDuration) : 20 // 20s
        self.longBreakInterval = d.object(forKey: Keys.longBreakInterval) != nil ? d.double(forKey: Keys.longBreakInterval) : 60 * 60 // 60m
        self.longBreakDuration = d.object(forKey: Keys.longBreakDuration) != nil ? d.double(forKey: Keys.longBreakDuration) : 5 * 60 // 5m
        self.idleThreshold = d.object(forKey: Keys.idleThreshold) != nil ? d.double(forKey: Keys.idleThreshold) : 3 * 60 // 3m
        
        if let rawDiscipline = d.string(forKey: Keys.discipline), let disc = DisciplineLevel(rawValue: rawDiscipline) {
            self.discipline = disc
        } else {
            self.discipline = .gentle
        }

        self.soundTheme = d.string(forKey: Keys.soundTheme) ?? "bell"
        self.soundEnabled = d.object(forKey: Keys.soundEnabled) != nil ? d.bool(forKey: Keys.soundEnabled) : true
        self.soundVolume = d.object(forKey: Keys.soundVolume) != nil ? d.double(forKey: Keys.soundVolume) : 0.8
        self.ambientVisual = d.string(forKey: Keys.ambientVisual) ?? "aurora"
        self.pauseOnScreenShare = d.object(forKey: Keys.pauseOnScreenShare) != nil ? d.bool(forKey: Keys.pauseOnScreenShare) : true
        self.pauseOnCameraMic = d.object(forKey: Keys.pauseOnCameraMic) != nil ? d.bool(forKey: Keys.pauseOnCameraMic) : true

        self.blinkReminderEnabled = d.object(forKey: Keys.blinkReminderEnabled) != nil ? d.bool(forKey: Keys.blinkReminderEnabled) : true
        self.blinkReminderInterval = d.object(forKey: Keys.blinkReminderInterval) != nil ? d.double(forKey: Keys.blinkReminderInterval) : 5 * 60
        self.postureReminderEnabled = d.object(forKey: Keys.postureReminderEnabled) != nil ? d.bool(forKey: Keys.postureReminderEnabled) : true
        self.postureReminderInterval = d.object(forKey: Keys.postureReminderInterval) != nil ? d.double(forKey: Keys.postureReminderInterval) : 15 * 60
        self.dailySnoozeLimit = d.object(forKey: Keys.dailySnoozeLimit) != nil ? d.integer(forKey: Keys.dailySnoozeLimit) : 5
    }
}
