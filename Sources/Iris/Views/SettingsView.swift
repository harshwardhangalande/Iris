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
        .padding(20)
        .frame(width: 580, height: 530)
    }

    // MARK: - Schedule Tab (Minimum 1 min for fast testing)
    private var scheduleTab: some View {
        Form {
            Section(header: Text("Short Break (20-20-20 Rule)").font(.headline)) {
                HStack {
                    Text("Break every:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { max(1, settings.shortBreakInterval / 60.0) },
                            set: { settings.shortBreakInterval = max(1, $0) * 60.0 }
                        ),
                        in: 1...60,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(ceil(settings.shortBreakInterval / 60))) min")
                        .frame(width: 55, alignment: .trailing)
                }

                HStack {
                    Text("Duration:")
                    Spacer()
                    Slider(
                        value: $settings.shortBreakDuration,
                        in: 5...60,
                        step: 5
                    )
                    .frame(width: 140)
                    Text("\(Int(settings.shortBreakDuration)) sec")
                        .frame(width: 55, alignment: .trailing)
                }
            }

            Divider()

            Section(header: Text("Long Rest Break").font(.headline)) {
                HStack {
                    Text("Break every:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { max(1, settings.longBreakInterval / 60.0) },
                            set: { settings.longBreakInterval = max(1, $0) * 60.0 }
                        ),
                        in: 1...120,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(ceil(settings.longBreakInterval / 60))) min")
                        .frame(width: 55, alignment: .trailing)
                }

                HStack {
                    Text("Duration:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { max(1, settings.longBreakDuration / 60.0) },
                            set: { settings.longBreakDuration = max(1, $0) * 60.0 }
                        ),
                        in: 1...15,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(ceil(settings.longBreakDuration / 60))) min")
                        .frame(width: 55, alignment: .trailing)
                }
            }

            Divider()

            Section(header: Text("Inactivity & Idle").font(.headline)) {
                HStack {
                    Text("Auto-pause when idle for:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { max(1, settings.idleThreshold / 60.0) },
                            set: { settings.idleThreshold = max(1, $0) * 60.0 }
                        ),
                        in: 1...10,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(ceil(settings.idleThreshold / 60))) min")
                        .frame(width: 55, alignment: .trailing)
                }
            }
        }
    }

    // MARK: - Discipline Tab
    private var disciplineTab: some View {
        Form {
            Section(header: Text("Discipline Mode").font(.headline)) {
                Picker("Level", selection: $settings.discipline) {
                    ForEach(DisciplineLevel.allCases, id: \.self) { level in
                        Text(level.title).tag(level)
                    }
                }
                .pickerStyle(.segmented)

                Text(settings.discipline.description)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
            }

            Divider()

            Section(header: Text("Snooze Limits").font(.headline)) {
                HStack {
                    Text("Max snoozes per day:")
                    Spacer()
                    Stepper("\(settings.dailySnoozeLimit)", value: $settings.dailySnoozeLimit, in: 0...20)
                }

                HStack {
                    Text("Snoozes used today:")
                    Spacer()
                    Text("\(stats.snoozesUsedToday) / \(settings.dailySnoozeLimit)")
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Appearance & Sound Tab (Live Visual, Audio Previews & Liquid Glass Sync)
    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ambient Break Visual").font(.headline)

            HStack(spacing: 16) {
                Picker("Theme", selection: $settings.ambientVisual) {
                    Text("Apple Liquid Glass").tag("liquid-glass")
                    Text("Aurora Glow").tag("aurora")
                    Text("Flowing Waves").tag("waves")
                    Text("Fireflies").tag("fireflies")
                    Text("Minimal Frosted Glass").tag("minimal")
                }
                .pickerStyle(.menu)
                .frame(width: 220)

                Button("▶ Preview Full-Screen") {
                    TimerManager.shared.triggerBreak(type: .custom(duration: 10, title: "Theme Preview"))
                }
                .buttonStyle(.borderedProminent)
            }

            // Live Embedded Visual Theme Preview Card
            ZStack {
                AmbientBackgroundView(theme: settings.ambientVisual)
                    .frame(height: 85)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.3), lineWidth: 4)
                            .frame(width: 40, height: 40)
                        Circle()
                            .trim(from: 0, to: 0.65)
                            .stroke(Color.teal, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .frame(width: 40, height: 40)
                            .rotationEffect(.degrees(-90))
                        Text("10s")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Live Preview: \(settings.ambientVisual.capitalized)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                        Text("Liquid Glass Intensity: \(Int(glassManager.effectiveIntensity * 100))%")
                            .font(.system(size: 11, weight: .regular, design: .rounded))
                            .foregroundColor(.white.opacity(0.75))
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
            )

            // Liquid Glass System Sync
            VStack(alignment: .leading, spacing: 6) {
                Toggle("Sync Liquid Glass with macOS System Settings", isOn: $glassManager.syncWithSystem)
                    .font(.subheadline)

                if glassManager.isReduceTransparencyActive {
                    HStack(spacing: 6) {
                        Image(systemName: "eye.slash.fill")
                            .foregroundColor(.yellow)
                        Text("macOS 'Reduce transparency' is ON: Iris is using high-contrast solid glass.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    HStack {
                        Text("Glass Intensity:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $glassManager.manualIntensity, in: 0.2...1.0)
                            .frame(width: 140)
                        Text("\(Int(glassManager.effectiveIntensity * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
            }
            .padding(.vertical, 2)

            Divider()

            Text("Audio Effects").font(.headline)

            Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)

            if settings.soundEnabled {
                HStack {
                    Picker("Sound Theme", selection: $settings.soundTheme) {
                        Text("Gentle Bell").tag("bell")
                        Text("Bubbles").tag("bubbles")
                        Text("Soft Flute").tag("flute")
                        Text("Acoustic Harp").tag("harp")
                        Text("Grand Piano").tag("piano")
                        Text("Twinkle").tag("twinkle")
                        Text("Subtle Whoosh").tag("whoosh")
                        Text("Iris Classic").tag("original")
                    }
                    .pickerStyle(.menu)
                    .frame(width: 220)
                    .onChange(of: settings.soundTheme) { newTheme in
                        AudioPlayerService.shared.playBreakStart(theme: newTheme)
                    }

                    Spacer()

                    Slider(value: $settings.soundVolume, in: 0.1...1.0)
                        .frame(width: 120)
                }

                HStack(spacing: 10) {
                    Button("▶ Preview Start") {
                        AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
                    }

                    Button("▶ Preview End") {
                        AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                    }

                    Button("▶ Preview Tick") {
                        AudioPlayerService.shared.playTick()
                    }
                }
                .padding(.top, 2)
            }

            Spacer()
        }
    }

    // MARK: - Wellness Tab
    private var wellnessTab: some View {
        Form {
            Section(header: Text("Blink Reminders").font(.headline)) {
                Toggle("Remind me to blink periodically", isOn: $settings.blinkReminderEnabled)

                if settings.blinkReminderEnabled {
                    HStack {
                        Text("Every:")
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.blinkReminderInterval / 60.0) },
                                set: { settings.blinkReminderInterval = max(1, $0) * 60.0 }
                            ),
                            in: 1...15,
                            step: 1
                        )
                        .frame(width: 140)
                        Text("\(Int(ceil(settings.blinkReminderInterval / 60))) min")
                            .frame(width: 55, alignment: .trailing)
                    }

                    Button("▶ Preview Blink Reminder") {
                        WellnessManager.shared.triggerBlinkReminder()
                    }
                }
            }

            Divider()

            Section(header: Text("Posture Reminders").font(.headline)) {
                Toggle("Remind me to correct posture", isOn: $settings.postureReminderEnabled)

                if settings.postureReminderEnabled {
                    HStack {
                        Text("Every:")
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { max(1, settings.postureReminderInterval / 60.0) },
                                set: { settings.postureReminderInterval = max(1, $0) * 60.0 }
                            ),
                            in: 1...30,
                            step: 1
                        )
                        .frame(width: 140)
                        Text("\(Int(ceil(settings.postureReminderInterval / 60))) min")
                            .frame(width: 55, alignment: .trailing)
                    }

                    Button("▶ Preview Posture Reminder") {
                        WellnessManager.shared.triggerPostureReminder()
                    }
                }
            }
        }
        .onChange(of: settings.blinkReminderEnabled) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.blinkReminderInterval) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.postureReminderEnabled) { _ in WellnessManager.shared.restartTimers() }
        .onChange(of: settings.postureReminderInterval) { _ in WellnessManager.shared.restartTimers() }
    }

    // MARK: - Smart Pause Tab
    private var smartPauseTab: some View {
        Form {
            Section(header: Text("Automatic Pause During Calls & Meetings").font(.headline)) {
                Toggle("Pause breaks when Camera or Mic is in use", isOn: $settings.pauseOnCameraMic)
                Text("Detects Zoom, Teams, Google Meet, FaceTime, Webex, and prevents overlays from interrupting you.")
                    .font(.footnote)
                    .foregroundColor(.secondary)

                Toggle("Pause breaks during Screen Sharing or Recording", isOn: $settings.pauseOnScreenShare)
                Text("Avoids showing overlay banners when presenting your screen or recording with OBS/QuickTime.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Stats Tab
    private var statsTab: some View {
        VStack(spacing: 24) {
            HStack(spacing: 20) {
                ZStack {
                    Circle()
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 8)
                        .frame(width: 90, height: 90)

                    Circle()
                        .trim(from: 0, to: CGFloat(stats.todayStats.eyeScore) / 100.0)
                        .stroke(Color.teal, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .frame(width: 90, height: 90)
                        .rotationEffect(.degrees(-90))

                    Text("\(stats.todayStats.eyeScore)%")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Today's Eye Health Score")
                        .font(.headline)
                    Text("Higher scores indicate consistent breaks and reduced eye strain.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.top, 10)

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    Text("Breaks Completed:")
                        .foregroundColor(.secondary)
                    Text("\(stats.todayStats.breaksCompleted)")
                        .bold()
                }

                GridRow {
                    Text("Breaks Snoozed:")
                        .foregroundColor(.secondary)
                    Text("\(stats.todayStats.breaksSnoozed)")
                        .bold()
                }

                GridRow {
                    Text("Breaks Skipped:")
                        .foregroundColor(.secondary)
                    Text("\(stats.todayStats.breaksSkipped)")
                        .bold()
                }

                GridRow {
                    Text("Total Screen Work Time:")
                        .foregroundColor(.secondary)
                    Text("\(Int(stats.todayStats.workTimeSeconds / 60)) minutes")
                        .bold()
                }
            }
            .padding(.horizontal, 30)

            Spacer()
        }
    }
}
