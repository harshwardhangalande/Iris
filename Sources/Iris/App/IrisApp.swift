import AppKit
import SwiftUI

#if DEBUG
final class IPCReceiver: NSObject {
    static let shared = IPCReceiver()

    func startListening() {
        let center = DistributedNotificationCenter.default()
        let actions: [(String, Selector)] = [
            ("com.iris.triggerWater", #selector(handleTriggerWater)),
            ("com.iris.triggerBlink", #selector(handleTriggerBlink)),
            ("com.iris.triggerPosture", #selector(handleTriggerPosture)),
            ("com.iris.triggerStretch", #selector(handleTriggerStretch)),
            ("com.iris.triggerBreath", #selector(handleTriggerBreath)),
            ("com.iris.setMascot", #selector(handleSetMascot)),
            ("com.iris.setCompanionEnabled", #selector(handleSetCompanionEnabled)),
            ("com.iris.setUIStyle", #selector(handleSetUIStyle)),
            ("com.iris.setReminderAnimation", #selector(handleSetReminderAnimation)),
            ("com.iris.setOrbPreset", #selector(handleSetOrbPreset)),
            ("com.iris.setPopupSize", #selector(handleSetPopupSize)),
            ("com.iris.setPopupScale", #selector(handleSetPopupScale)),
            ("com.iris.setPopupDuration", #selector(handleSetPopupDuration)),
            ("com.iris.togglePreview", #selector(handleTogglePreview)),
            ("com.iris.resetWellnessPosition", #selector(handleResetWellnessPosition)),
            ("com.iris.setWellnessPosition", #selector(handleSetWellnessPosition)),
            ("com.iris.openSettings", #selector(handleOpenSettings)),
            ("com.iris.openWellness", #selector(handleOpenWellness)),
            ("com.iris.openStats", #selector(handleOpenStats)),
            ("com.iris.openGeneral", #selector(handleOpenGeneral)),
            ("com.iris.openCompanion", #selector(handleOpenCompanion)),
            ("com.iris.openSounds", #selector(handleOpenSounds)),
            ("com.iris.openPlannedBreaks", #selector(handleOpenPlannedBreaks)),
            ("com.iris.editFirstPlannedBreak", #selector(handleEditFirstPlannedBreak)),
            ("com.iris.toggleLaunchAtLogin", #selector(handleToggleLaunchAtLogin)),
            ("com.iris.showPopover", #selector(handleShowPopover)),
            ("com.iris.showPopoverNow", #selector(handleShowPopoverNow)),
            ("com.iris.showPopoverStats", #selector(handleShowPopoverStats)),
            ("com.iris.showPopoverYesterday", #selector(handleShowPopoverYesterday)),
            ("com.iris.openStatsOverall", #selector(handleOpenStatsOverall)),
            ("com.iris.openStatsMonthly", #selector(handleOpenStatsMonthly)),
            ("com.iris.seedSampleStats", #selector(handleSeedSampleStats)),
            ("com.iris.advanceSkip", #selector(handleAdvanceSkip)),
            ("com.iris.snoozeBreak", #selector(handleSnoozeBreak)),
            ("com.iris.triggerBreak", #selector(handleTriggerBreak)),
            ("com.iris.dismissBreak", #selector(handleDismissBreak)),
            ("com.iris.startWork", #selector(handleStartWork)),
            ("com.iris.pauseMedia", #selector(handlePauseMedia)),
            ("com.iris.resumeMedia", #selector(handleResumeMedia)),
            ("com.iris.checkMedia", #selector(handleCheckMedia)),
            ("com.iris.testLockScreen", #selector(handleTestLockScreen)),
            ("com.iris.dismissLockScreen", #selector(handleDismissLockScreen)),
            ("com.iris.resetTodayStats", #selector(handleResetTodayStats)),
            ("com.iris.resetAllStats", #selector(handleResetAllStats)),
            ("com.iris.testHapticTap", #selector(handleTestHapticTap)),
            ("com.iris.testHapticPulse", #selector(handleTestHapticPulse)),
            ("com.iris.testHapticTick", #selector(handleTestHapticTick)),
            ("com.iris.previewGlow", #selector(handlePreviewGlow)),
            ("com.iris.cancelGlow", #selector(handleCancelGlow)),
            ("com.iris.triggerCelebration", #selector(handleTriggerCelebration)),
            ("com.iris.triggerAllPopups", #selector(handleTriggerAllPopups)),
            ("com.iris.dismissReminders", #selector(handleDismissReminders)),
            ("com.iris.toggleMenuBarTimer", #selector(handleToggleMenuBarTimer)),
            ("com.iris.previewNotchWhisper", #selector(handlePreviewNotchWhisper)),
            ("com.iris.previewNotchWhisperExpanded", #selector(handlePreviewNotchWhisperExpanded)),
            ("com.iris.dismissNotchWhisper", #selector(handleDismissNotchWhisper)),
            ("com.iris.toggleNotchWhisper", #selector(handleToggleNotchWhisper)),
            ("com.iris.triggerPetReaction", #selector(handleTriggerPetReaction)),
            ("com.iris.swipeDismissReminders", #selector(handleSwipeDismissReminders)),
            ("com.iris.showRankChart", #selector(handleShowRankChart)),
            ("com.iris.showMonthCalendar", #selector(handleShowMonthCalendar)),
            ("com.iris.openOnboarding", #selector(handleOpenOnboarding)),
            ("com.iris.setOnboardingStep", #selector(handleSetOnboardingStep)),
            ("com.iris.runDemoBreak", #selector(handleRunDemoBreak))
        ]

        for (name, selector) in actions {
            center.addObserver(self, selector: selector, name: NSNotification.Name(name), object: nil, suspensionBehavior: .deliverImmediately)
        }
    }

    @objc private func handleTriggerWater() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerWaterReminder(isPreview: true)
        }
    }
    @objc private func handleTriggerBlink() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerBlinkReminder(isPreview: true)
        }
    }
    @objc private func handleTriggerPosture() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerPostureReminder(isPreview: true)
        }
    }
    @objc private func handleTriggerStretch() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerStretchReminder(isPreview: true)
        }
    }
    @objc private func handleTriggerBreath() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerDeepBreathReminder(isPreview: true)
        }
    }
    @objc private func handleTriggerAllPopups() {
        DispatchQueue.main.async {
            WellnessManager.shared.triggerAllRemindersPreview()
        }
    }
    @objc private func handleSetMascot(_ notification: Notification) {
        DispatchQueue.main.async {
            if let characterStr = notification.object as? String,
               let character = MascotCharacter(rawValue: characterStr) {
                AppSettings.shared.activeMascot = character
                WellnessManager.shared.triggerAllRemindersPreview(character: character)
            }
        }
    }
    @objc private func handleSetCompanionEnabled(_ notification: Notification) {
        DispatchQueue.main.async {
            if let raw = notification.object as? String {
                let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                AppSettings.shared.companionEnabled = ["true", "1", "yes", "on"].contains(normalized)
            }
        }
    }
    @objc private func handleSetUIStyle(_ notification: Notification) {
        DispatchQueue.main.async {
            if let styleStr = notification.object as? String,
               let style = IrisUIStyle(rawValue: styleStr.lowercased()) {
                AppSettings.shared.uiStyle = style
            }
        }
    }
    @objc private func handleSetReminderAnimation(_ notification: Notification) {
        DispatchQueue.main.async {
            if let anim = notification.object as? String,
               let style = ReminderAnimationStyle.fromStoredValue(anim) {
                AppSettings.shared.reminderStyle = style
                if anim.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "held" {
                    AppSettings.shared.holdToConfirmEnabled = true
                }
            }
        }
    }
    @objc private func handleSetOrbPreset(_ notification: Notification) {
        DispatchQueue.main.async {
            if let raw = notification.object as? String,
               let preset = OrbColorPreset(rawValue: raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
                AppSettings.shared.orbColorPreset = preset
            }
        }
    }
    @objc private func handleSetPopupSize(_ notification: Notification) {
        DispatchQueue.main.async {
            guard let raw = notification.object as? String else { return }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let size = WellnessPopupSize(rawValue: trimmed) {
                AppSettings.shared.wellnessPopupScale = Double(size.scaleFactor)
            } else if let scale = Double(trimmed), scale.isFinite {
                AppSettings.shared.wellnessPopupScale = scale
            }
        }
    }
    @objc private func handleSetPopupScale(_ notification: Notification) {
        DispatchQueue.main.async {
            if let raw = notification.object as? String, let scale = Double(raw.trimmingCharacters(in: .whitespacesAndNewlines)), scale.isFinite {
                AppSettings.shared.wellnessPopupScale = scale
            }
        }
    }
    @objc private func handleSetPopupDuration(_ notification: Notification) {
        DispatchQueue.main.async {
            if let raw = notification.object as? String, let secs = Double(raw.trimmingCharacters(in: .whitespacesAndNewlines)), secs.isFinite {
                AppSettings.shared.wellnessPopupDuration = secs
            }
        }
    }
    @objc private func handleTogglePreview() {
        DispatchQueue.main.async {
            WellnessManager.shared.togglePreview()
        }
    }
    @objc private func handleResetWellnessPosition() {
        DispatchQueue.main.async {
            AppSettings.shared.wellnessVerticalPosition = 0.0625
            AppSettings.shared.wellnessHorizontalPosition = 0.50
        }
    }
    @objc private func handleSetWellnessPosition(_ notification: Notification) {
        DispatchQueue.main.async {
            if let obj = notification.object as? String {
                let parts = obj.split(separator: ":")
                if parts.count == 2, let h = Double(parts[0]), let v = Double(parts[1]), h.isFinite, v.isFinite {
                    AppSettings.shared.wellnessHorizontalPosition = min(max(h, 0.05), 0.95)
                    AppSettings.shared.wellnessVerticalPosition = min(max(v, 0.02), 0.90)
                }
            }
            if let str = notification.userInfo?["vertical"] as? String, let v = Double(str), v.isFinite {
                AppSettings.shared.wellnessVerticalPosition = min(max(v, 0.02), 0.90)
            }
            if let str = notification.userInfo?["horizontal"] as? String, let h = Double(str), h.isFinite {
                AppSettings.shared.wellnessHorizontalPosition = min(max(h, 0.05), 0.95)
            }
        }
    }
    @objc private func handleOpenSettings() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettings()
        }
    }
    @objc private func handleOpenWellness() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .wellness)
        }
    }
    @objc private func handleOpenStats() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .stats)
        }
    }
    @objc private func handleOpenGeneral() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .general)
        }
    }
    @objc private func handleOpenCompanion() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .companion)
        }
    }
    @objc private func handleOpenSounds() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .sounds)
        }
    }
    @objc private func handleOpenPlannedBreaks() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .plannedBreaks)
        }
    }
    @objc private func handleEditFirstPlannedBreak() {
        DispatchQueue.main.async {
            MenuBarManager.shared.openSettingsTab(section: .plannedBreaks)
            if let first = AppSettings.shared.plannedBreaks.first {
                SettingsViewModel.shared.startEditing(plannedBreak: first)
            }
        }
    }
    @objc private func handleToggleLaunchAtLogin() {
        DispatchQueue.main.async { LaunchAtLoginManager.shared.toggle() }
    }
    @objc private func handleShowPopover() {
        DispatchQueue.main.async { MenuBarManager.shared.showPopover() }
    }
    @objc private func handleShowPopoverNow() {
        DispatchQueue.main.async { MenuBarManager.shared.showPopover(tab: "Now") }
    }
    @objc private func handleShowPopoverStats() {
        DispatchQueue.main.async { MenuBarManager.shared.showPopover(tab: "Stats") }
    }
    @objc private func handleShowPopoverYesterday() {
        DispatchQueue.main.async {
            MenuBarManager.shared.showPopover(tab: "Stats")
            PopoverViewModel.shared.selectedDateOffset = -1
        }
    }
    @objc private func handleOpenStatsOverall() {
        DispatchQueue.main.async {
            SettingsViewModel.shared.selectedStatsSubTab = .overall
            MenuBarManager.shared.openSettingsTab(section: .stats)
        }
    }
    @objc private func handleOpenStatsMonthly() {
        DispatchQueue.main.async {
            SettingsViewModel.shared.selectedStatsSubTab = .monthly
            MenuBarManager.shared.openSettingsTab(section: .stats)
        }
    }
    @objc private func handleSeedSampleStats() {
        DispatchQueue.main.async { StatsManager.shared.seedSampleMonthDataForTesting() }
    }
    @objc private func handleAdvanceSkip() {
        DispatchQueue.main.async { TimerManager.shared.advanceSkipUpcomingBreak() }
    }
    @objc private func handleSnoozeBreak() {
        DispatchQueue.main.async { TimerManager.shared.snoozeBreak(seconds: 300) }
    }
    @objc private func handleTriggerBreak() {
        DispatchQueue.main.async { TimerManager.shared.triggerBreak(type: .shortBreak) }
    }
    @objc private func handleDismissBreak() {
        DispatchQueue.main.async { TimerManager.shared.skipBreak() }
    }
    @objc private func handleStartWork() {
        DispatchQueue.main.async { TimerManager.shared.startWorkMode() }
    }
    @objc private func handlePauseMedia() {
        DispatchQueue.main.async { MediaPlaybackManager.shared.pauseMediaOnBreakStart() }
    }
    @objc private func handleResumeMedia() {
        DispatchQueue.main.async { MediaPlaybackManager.shared.resumeMediaOnBreakEnd() }
    }
    @objc private func handleCheckMedia() {
        MediaPlaybackManager.shared.checkIsPlaying { isPlaying in
            print("IPC checkMedia isPlaying: \(isPlaying)")
            fflush(stdout)
        }
    }
    @objc private func handleTestLockScreen() {
        DispatchQueue.main.async { LockScreenWidgetController.shared.togglePreview() }
    }
    @objc private func handleDismissLockScreen() {
        DispatchQueue.main.async { LockScreenWidgetController.shared.dismissWidget() }
    }
    @objc private func handleResetTodayStats() {
        DispatchQueue.main.async { StatsManager.shared.resetTodayStats() }
    }
    @objc private func handleResetAllStats() {
        DispatchQueue.main.async { StatsManager.shared.resetAllStats() }
    }
    @objc private func handleTestHapticTap() {
        DispatchQueue.main.async { HapticFeedbackService.shared.buttonTap() }
    }
    @objc private func handleTestHapticPulse() {
        DispatchQueue.main.async { HapticFeedbackService.shared.breakCompleted() }
    }
    @objc private func handleTestHapticTick() {
        DispatchQueue.main.async { HapticFeedbackService.shared.countdownTick() }
    }
    @objc private func handlePreviewGlow() {
        DispatchQueue.main.async {
            ScreenEdgeGlowController.shared.previewGlow(duration: 4.0)
        }
    }
    @objc private func handleCancelGlow() {
        DispatchQueue.main.async {
            ScreenEdgeGlowController.shared.cancelPreview()
        }
    }
    @objc private func handleTriggerCelebration() {
        DispatchQueue.main.async {
            CelebrationOverlayController.shared.presentCelebration()
        }
    }
    @objc private func handleShowRankChart() {
        DispatchQueue.main.async {
            MenuBarManager.shared.showPopover(tab: "Now")
            PopoverViewModel.shared.showIdentityRankChart = true
        }
    }
    @objc private func handleShowMonthCalendar() {
        DispatchQueue.main.async {
            MenuBarManager.shared.showPopover(tab: "Stats")
            PopoverViewModel.shared.showScreenScoreExplainer = false
            PopoverViewModel.shared.showMonthCalendarView = true
        }
    }
    @objc private func handleDismissReminders() {
        DispatchQueue.main.async {
            WellnessManager.shared.dismissAll()
        }
    }
    @objc private func handleToggleMenuBarTimer() {
        DispatchQueue.main.async {
            AppSettings.shared.showMenuBarTimer.toggle()
        }
    }
    @objc private func handlePreviewNotchWhisper() {
        DispatchQueue.main.async {
            NotchWhisperController.shared.previewWhisper(duration: 12.0, expanded: false)
        }
    }
    @objc private func handlePreviewNotchWhisperExpanded() {
        DispatchQueue.main.async {
            NotchWhisperController.shared.previewWhisper(duration: 12.0, expanded: true)
        }
    }
    @objc private func handleDismissNotchWhisper() {
        DispatchQueue.main.async {
            NotchWhisperController.shared.cancelPreview()
        }
    }
    @objc private func handleToggleNotchWhisper() {
        DispatchQueue.main.async {
            AppSettings.shared.notchWhisperEnabled.toggle()
        }
    }
    @objc private func handleTriggerPetReaction() {
        DispatchQueue.main.async {
            PopoverViewModel.shared.triggerPetReaction(
                character: AppSettings.shared.activeMascot,
                eyeScore: StatsManager.shared.todayStats.eyeScore,
                streakDays: StatsManager.shared.currentStreakDays
            )
            MenuBarManager.shared.showPopover(tab: "Now")
        }
    }
    @objc private func handleSwipeDismissReminders() {
        DispatchQueue.main.async {
            WellnessManager.shared.dismissBySwipingRight()
        }
    }
    @objc private func handleOpenOnboarding() {
        DispatchQueue.main.async {
            OnboardingManager.shared.replayTour()
        }
    }
    @objc private func handleSetOnboardingStep(_ notification: Notification) {
        DispatchQueue.main.async {
            if let rawStr = notification.object as? String,
               let stepInt = Int(rawStr),
               let step = OnboardingStep(rawValue: stepInt) {
                if !OnboardingManager.shared.isPresenting {
                    OnboardingManager.shared.startFlow(at: step, replay: true)
                } else {
                    OnboardingManager.shared.goToStep(step)
                }
            }
        }
    }

    @objc private func handleRunDemoBreak(_ notification: Notification) {
        DispatchQueue.main.async {
            if !OnboardingManager.shared.isPresenting {
                OnboardingManager.shared.startFlow(at: .findIris, replay: true)
            }
            if let spec = notification.object as? String {
                let parts = spec.split(separator: "|").map(String.init)
                if parts.count >= 1, let style = IrisUIStyle(rawValue: parts[0]) {
                    OnboardingManager.shared.draft.uiStyle = style
                }
                if parts.count >= 2, let theme = IrisColorTheme(rawValue: parts[1]) {
                    OnboardingManager.shared.draft.colorTheme = theme
                }
                if parts.count >= 3, let mascot = MascotCharacter(rawValue: parts[2]) {
                    OnboardingManager.shared.draft.activeMascot = mascot
                }
            }
            OnboardingManager.shared.runDemoBreak()
        }
    }
}
#endif

@main
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory app (menu bar only, no dock icon, LSUIElement = true)
        NSApp.setActivationPolicy(.accessory)

        // Initialize core services
        _ = MenuBarManager.shared
        _ = BreakOverlayController.shared
        _ = CelebrationOverlayController.shared
        _ = WellnessManager.shared
        _ = MeetingDetector.shared
        _ = ScreenEdgeGlowController.shared
        _ = NotchWhisperController.shared
        _ = LockScreenWidgetController.shared
        _ = MediaPlaybackManager.shared
        _ = VideoPlaybackDetector.shared

        // Show first-launch setup flow on clean install (or --reset-onboarding) before starting breaks
        let showingOnboarding = OnboardingManager.shared.handleAppLaunch()

        if !showingOnboarding && (AppSettings.shared.autoStartOnLaunch || LaunchAtLoginManager.shared.isEnabled) {
            TimerManager.shared.startWorkMode()
            print("Iris started automatically: 20-minute countdown active towards next vision rest break.")
        }

        #if DEBUG
        // Debug-only test IPC listener (disabled in Release builds to block local IPC spoofing)
        IPCReceiver.shared.startListening()
        #endif

        print("Iris initialized successfully in menu bar. No windows shown on launch.")
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
