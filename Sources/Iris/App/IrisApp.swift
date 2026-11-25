import AppKit
import SwiftUI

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
            ("com.iris.setReminderAnimation", #selector(handleSetReminderAnimation)),
            ("com.iris.togglePreview", #selector(handleTogglePreview)),
            ("com.iris.resetWellnessPosition", #selector(handleResetWellnessPosition)),
            ("com.iris.setWellnessPosition", #selector(handleSetWellnessPosition)),
            ("com.iris.openSettings", #selector(handleOpenSettings)),
            ("com.iris.openWellness", #selector(handleOpenWellness)),
            ("com.iris.openStats", #selector(handleOpenStats)),
            ("com.iris.openGeneral", #selector(handleOpenGeneral)),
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
            ("com.iris.swipeDismissReminders", #selector(handleSwipeDismissReminders))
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
    @objc private func handleSetReminderAnimation(_ notification: Notification) {
        DispatchQueue.main.async {
            if let anim = notification.object as? String {
                AppSettings.shared.reminderAnimation = anim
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
                if parts.count == 2, let h = Double(parts[0]), let v = Double(parts[1]) {
                    AppSettings.shared.wellnessHorizontalPosition = h
                    AppSettings.shared.wellnessVerticalPosition = v
                }
            }
            if let str = notification.userInfo?["vertical"] as? String, let v = Double(str) {
                AppSettings.shared.wellnessVerticalPosition = v
            }
            if let str = notification.userInfo?["horizontal"] as? String, let h = Double(str) {
                AppSettings.shared.wellnessHorizontalPosition = h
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
        LaunchAtLoginManager.shared.toggle()
    }
    @objc private func handleShowPopover() {
        MenuBarManager.shared.showPopover()
    }
    @objc private func handleShowPopoverNow() {
        MenuBarManager.shared.showPopover(tab: "Now")
    }
    @objc private func handleShowPopoverStats() {
        MenuBarManager.shared.showPopover(tab: "Stats")
    }
    @objc private func handleShowPopoverYesterday() {
        MenuBarManager.shared.showPopover(tab: "Stats")
        PopoverViewModel.shared.selectedDateOffset = -1
    }
    @objc private func handleOpenStatsOverall() {
        SettingsViewModel.shared.selectedStatsSubTab = .overall
        MenuBarManager.shared.openSettingsTab(section: .stats)
    }
    @objc private func handleOpenStatsMonthly() {
        SettingsViewModel.shared.selectedStatsSubTab = .monthly
        MenuBarManager.shared.openSettingsTab(section: .stats)
    }
    @objc private func handleSeedSampleStats() {
        StatsManager.shared.seedSampleMonthDataForTesting()
    }
    @objc private func handleAdvanceSkip() {
        TimerManager.shared.advanceSkipUpcomingBreak()
    }
    @objc private func handleSnoozeBreak() {
        DispatchQueue.main.async {
            TimerManager.shared.snoozeBreak(seconds: 300)
        }
    }
    @objc private func handleTriggerBreak() {
        TimerManager.shared.triggerBreak(type: .shortBreak)
    }
    @objc private func handleDismissBreak() {
        TimerManager.shared.skipBreak()
    }
    @objc private func handleStartWork() {
        TimerManager.shared.startWorkMode()
    }
    @objc private func handlePauseMedia() {
        MediaPlaybackManager.shared.pauseMediaOnBreakStart()
    }
    @objc private func handleResumeMedia() {
        MediaPlaybackManager.shared.resumeMediaOnBreakEnd()
    }
    @objc private func handleCheckMedia() {
        MediaPlaybackManager.shared.checkIsPlaying { isPlaying in
            print("IPC checkMedia isPlaying: \(isPlaying)")
            fflush(stdout)
        }
    }
    @objc private func handleTestLockScreen() {
        LockScreenWidgetController.shared.togglePreview()
    }
    @objc private func handleDismissLockScreen() {
        LockScreenWidgetController.shared.dismissWidget()
    }
    @objc private func handleResetTodayStats() {
        StatsManager.shared.resetTodayStats()
    }
    @objc private func handleResetAllStats() {
        StatsManager.shared.resetAllStats()
    }
    @objc private func handleTestHapticTap() {
        HapticFeedbackService.shared.buttonTap()
    }
    @objc private func handleTestHapticPulse() {
        HapticFeedbackService.shared.breakCompleted()
    }
    @objc private func handleTestHapticTick() {
        HapticFeedbackService.shared.countdownTick()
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
}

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
        _ = AutomationManager.shared
        _ = ScreenEdgeGlowController.shared
        _ = NotchWhisperController.shared
        _ = LockScreenWidgetController.shared
        _ = MediaPlaybackManager.shared
        _ = VideoPlaybackDetector.shared

        // Automatically start counter when app starts at login or on launch (default 20 min break interval)
        if AppSettings.shared.autoStartOnLaunch || LaunchAtLoginManager.shared.isEnabled {
            TimerManager.shared.startWorkMode()
            print("Iris started automatically: 20-minute countdown active towards next vision rest break.")
        }

        // Start Distributed Notification IPC Listener with .deliverImmediately
        IPCReceiver.shared.startListening()

        print("Iris initialized successfully in menu bar. No windows shown on launch.")
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
