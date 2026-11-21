import SwiftUI

public struct SettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared

    public init() {}

    public var body: some View {
        TabView {
            scheduleTab
                .tabItem {
                    Label("Schedule", systemImage: "clock")
                }

            disciplineTab
                .tabItem {
                    Label("Discipline", systemImage: "shield.lefthalf.filled")
                }

            appearanceTab
                .tabItem {
                    Label("Theme & Sound", systemImage: "waveform.circle")
                }

            wellnessTab
                .tabItem {
                    Label("Wellness", systemImage: "figure.walk")
                }

            smartPauseTab
                .tabItem {
                    Label("Smart Pause", systemImage: "video.slash")
                }

            statsTab
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.xaxis")
                }
        }
        .frame(width: 580, height: 530)
    }

    // MARK: - Reusable Grouped Card Helper
    private func settingsCard<Content: View>(
        icon: String,
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.teal)
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
            }

            VStack(spacing: 12) {
                content()
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(nsColor: .separatorColor).opacity(0.3), lineWidth: 1)
            )
        }
    }

    // MARK: - 1. Schedule Tab (Minimum 1 min for fast testing)
    private var scheduleTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "hourglass", title: "Short Break (20-20-20 Rule)") {
                    HStack {
                        Text("Break every")
                            .font(.system(size: 13))
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.shortBreakInterval / 60.0) },
                                set: { settings.shortBreakInterval = max(1, $0) * 60.0 }
                            ),
                            in: 1...60,
                            step: 1
                        )
                        .frame(width: 160)
                        Text("\(Int(ceil(settings.shortBreakInterval / 60))) min")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 55, alignment: .trailing)
                    }

                    HStack {
                        Text("Duration")
                            .font(.system(size: 13))
                        Spacer()
                        Slider(
                            value: $settings.shortBreakDuration,
                            in: 5...60,
                            step: 5
                        )
                        .frame(width: 160)
                        Text("\(Int(settings.shortBreakDuration)) sec")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 55, alignment: .trailing)
                    }
                }

                settingsCard(icon: "cup.and.saucer", title: "Long Rest Break") {
                    HStack {
                        Text("Break every")
                            .font(.system(size: 13))
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.longBreakInterval / 60.0) },
                                set: { settings.longBreakInterval = max(1, $0) * 60.0 }
                            ),
                            in: 1...120,
                            step: 1
                        )
                        .frame(width: 160)
                        Text("\(Int(ceil(settings.longBreakInterval / 60))) min")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 55, alignment: .trailing)
                    }

                    HStack {
                        Text("Duration")
                            .font(.system(size: 13))
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.longBreakDuration / 60.0) },
                                set: { settings.longBreakDuration = max(1, $0) * 60.0 }
                            ),
                            in: 1...15,
                            step: 1
                        )
                        .frame(width: 160)
                        Text("\(Int(ceil(settings.longBreakDuration / 60))) min")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 55, alignment: .trailing)
                    }
                }

                settingsCard(icon: "moon.stars", title: "Inactivity & Smart Idle") {
                    HStack {
                        Text("Auto-pause when idle for")
                            .font(.system(size: 13))
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.idleThreshold / 60.0) },
                                set: { settings.idleThreshold = max(1, $0) * 60.0 }
                            ),
                            in: 1...10,
                            step: 1
                        )
                        .frame(width: 160)
                        Text("\(Int(ceil(settings.idleThreshold / 60))) min")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .frame(width: 55, alignment: .trailing)
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - 2. Discipline Tab
    private var disciplineTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "shield.lefthalf.filled", title: "Discipline Mode") {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("", selection: $settings.discipline) {
                            ForEach(DisciplineLevel.allCases, id: \.self) { level in
                                Text(level.title).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Text(settings.discipline.description)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)
                    }
                }

                settingsCard(icon: "clock.arrow.circlepath", title: "Snooze Limits") {
                    HStack {
                        Text("Max snoozes allowed per day")
                            .font(.system(size: 13))
                        Spacer()
                        HStack(spacing: 8) {
                            Text("\(settings.dailySnoozeLimit)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .frame(width: 28, alignment: .center)
                            Stepper("", value: $settings.dailySnoozeLimit, in: 0...20)
                                .labelsHidden()
                        }
                    }

                    Divider()

                    HStack {
                        Text("Snoozes used today")
                            .font(.system(size: 13))
                        Spacer()
                        Text("\(stats.snoozesUsedToday) / \(settings.dailySnoozeLimit)")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - 3. Theme & Sound Tab (Live Visual, Audio Previews & Liquid Glass Sync)
    private var appearanceTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "sparkles", title: "Ambient Break Visual") {
                    HStack {
                        Text("Visual Theme")
                            .font(.system(size: 13))
                        Spacer()
                        Picker("", selection: $settings.ambientVisual) {
                            Text("Apple Liquid Glass").tag("liquid-glass")
                            Text("Aurora Glow").tag("aurora")
                            Text("Flowing Waves").tag("waves")
                            Text("Fireflies").tag("fireflies")
                            Text("Minimal Frosted Glass").tag("minimal")
                        }
                        .labelsHidden()
                        .frame(width: 180)

                        Button("▶ Preview Full-Screen") {
                            TimerManager.shared.triggerBreak(type: .shortBreak)
                        }
                    }

                    // Live Animated Preview Box
                    ZStack {
                        AmbientBackgroundView(theme: settings.ambientVisual)
                            .frame(height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                        HStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .stroke(Color.white.opacity(0.3), lineWidth: 3)
                                    .frame(width: 36, height: 36)
                                Circle()
                                    .trim(from: 0, to: 0.65)
                                    .stroke(Color.teal, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                    .frame(width: 36, height: 36)
                                    .rotationEffect(.degrees(-90))
                                Text("10s")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Live Preview: \(settings.ambientVisual.capitalized)")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(.white)
                                Text("Liquid Glass Intensity: \(Int(glassManager.effectiveIntensity * 100))%")
                                    .font(.system(size: 11, design: .rounded))
                                    .foregroundColor(.white.opacity(0.75))
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )

                    Divider()

                    Toggle("Sync Liquid Glass with macOS System Settings", isOn: $glassManager.syncWithSystem)
                        .font(.system(size: 13))

                    if glassManager.isReduceTransparencyActive {
                        HStack(spacing: 6) {
                            Image(systemName: "eye.slash.fill")
                                .foregroundColor(.yellow)
                            Text("macOS 'Reduce transparency' is active: high-contrast solid glass is enabled.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    } else {
                        HStack {
                            Text("Glass Intensity")
                                .font(.system(size: 13))
                            Spacer()
                            Slider(value: $glassManager.manualIntensity, in: 0.2...1.0)
                                .frame(width: 160)
                            Text("\(Int(glassManager.effectiveIntensity * 100))%")
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary)
                                .frame(width: 45, alignment: .trailing)
                        }
                    }
                }

                settingsCard(icon: "waveform.circle", title: "Audio Effects & Chimes") {
                    Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)
                        .font(.system(size: 13))

                    if settings.soundEnabled {
                        Divider()

                        HStack {
                            Text("Sound Theme")
                                .font(.system(size: 13))
                            Spacer()
                            Picker("", selection: $settings.soundTheme) {
                                Text("Gentle Bell").tag("bell")
                                Text("Bubbles").tag("bubbles")
                                Text("Soft Flute").tag("flute")
                                Text("Acoustic Harp").tag("harp")
                                Text("Grand Piano").tag("piano")
                                Text("Twinkle").tag("twinkle")
                                Text("Subtle Whoosh").tag("whoosh")
                                Text("Iris Classic").tag("original")
                            }
                            .labelsHidden()
                            .frame(width: 160)
                            .onChange(of: settings.soundTheme) { newTheme in
                                AudioPlayerService.shared.playBreakStart(theme: newTheme)
                            }
                        }

                        HStack {
                            Text("Volume")
                                .font(.system(size: 13))
                            Spacer()
                            Image(systemName: "speaker.wave.1")
                                .foregroundColor(.secondary)
                                .font(.system(size: 12))
                            Slider(value: $settings.soundVolume, in: 0.1...1.0)
                                .frame(width: 140)
                            Image(systemName: "speaker.wave.3")
                                .foregroundColor(.secondary)
                                .font(.system(size: 12))
                        }

                        Divider()

                        HStack(spacing: 12) {
                            Text("Test Audio:")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("▶ Start Chime") {
                                AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
                            }
                            Button("▶ End Chime") {
                                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                            }
                            Button("▶ Tick") {
                                AudioPlayerService.shared.playTick()
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - 4. Wellness Tab
    private var wellnessTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "eye", title: "Blink Reminders") {
                    Toggle("Remind me to blink periodically", isOn: $settings.blinkReminderEnabled)
                        .font(.system(size: 13))

                    if settings.blinkReminderEnabled {
                        Divider()

                        HStack {
                            Text("Remind every")
                                .font(.system(size: 13))
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.blinkReminderInterval / 60.0) },
                                    set: { settings.blinkReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 1...15,
                                step: 1
                            )
                            .frame(width: 160)
                            Text("\(Int(ceil(settings.blinkReminderInterval / 60))) min")
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary)
                                .frame(width: 55, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Blink Reminder") {
                                WellnessManager.shared.triggerBlinkReminder()
                            }
                        }
                    }
                }

                settingsCard(icon: "figure.walk", title: "Posture Reminders") {
                    Toggle("Remind me to correct posture", isOn: $settings.postureReminderEnabled)
                        .font(.system(size: 13))

                    if settings.postureReminderEnabled {
                        Divider()

                        HStack {
                            Text("Remind every")
                                .font(.system(size: 13))
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.postureReminderInterval / 60.0) },
                                    set: { settings.postureReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 1...30,
                                step: 1
                            )
                            .frame(width: 160)
                            Text("\(Int(ceil(settings.postureReminderInterval / 60))) min")
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary)
                                .frame(width: 55, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Posture Reminder") {
                                WellnessManager.shared.triggerPostureReminder()
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .onChange(of: settings.blinkReminderEnabled) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.blinkReminderInterval) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.postureReminderEnabled) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.postureReminderInterval) { _ in WellnessManager.shared.restartTimers() }
    }

    // MARK: - 5. Smart Pause Tab
    private var smartPauseTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "video.fill", title: "Video Conferencing & Calls") {
                    Toggle("Pause breaks when Camera or Mic is in use", isOn: $settings.pauseOnCameraMic)
                        .font(.system(size: 13))

                    Text("Detects Zoom, Teams, Google Meet, FaceTime, Webex, and Slack, preventing overlay interruptions during active conversations.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineSpacing(2)
                }

                settingsCard(icon: "record.circle", title: "Screen Sharing & Presentation") {
                    Toggle("Pause breaks during Screen Sharing or Recording", isOn: $settings.pauseOnScreenShare)
                        .font(.system(size: 13))

                    Text("Avoids showing overlay banners when presenting your screen or recording with OBS, QuickTime, or meeting software.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineSpacing(2)
                }
            }
            .padding(24)
        }
    }

    // MARK: - 6. Stats Tab
    private var statsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard(icon: "chart.bar.xaxis", title: "Today's Eye Health Score") {
                    HStack(spacing: 24) {
                        ZStack {
                            Circle()
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 8)
                                .frame(width: 80, height: 80)

                            Circle()
                                .trim(from: 0, to: CGFloat(stats.todayStats.eyeScore) / 100.0)
                                .stroke(Color.teal, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                                .frame(width: 80, height: 80)
                                .rotationEffect(.degrees(-90))

                            Text("\(stats.todayStats.eyeScore)%")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Screen Wellness Index")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Calculated from short break adherence, snooze count, and continuous screen time.")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .lineSpacing(2)
                        }
                    }
                    .padding(.vertical, 4)
                }

                settingsCard(icon: "list.bullet.clipboard", title: "Daily Summary") {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                        GridRow {
                            Text("Breaks Completed:")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksCompleted)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }

                        GridRow {
                            Text("Breaks Snoozed:")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksSnoozed)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }

                        GridRow {
                            Text("Breaks Skipped:")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksSkipped)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }

                        GridRow {
                            Text("Total Screen Work Time:")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                            Text("\(Int(stats.todayStats.workTimeSeconds / 60)) minutes")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}
