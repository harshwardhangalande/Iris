import SwiftUI

public struct SettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared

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
        .frame(width: 540, height: 460)
    }

    // MARK: - Schedule Tab
    private var scheduleTab: some View {
        Form {
            Section(header: Text("Short Break (20-20-20 Rule)").font(.headline)) {
                HStack {
                    Text("Break every:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { settings.shortBreakInterval / 60.0 },
                            set: { settings.shortBreakInterval = $0 * 60.0 }
                        ),
                        in: 5...60,
                        step: 5
                    )
                    .frame(width: 140)
                    Text("\(Int(settings.shortBreakInterval / 60)) min")
                        .frame(width: 55, alignment: .trailing)
                }

                HStack {
                    Text("Duration:")
                    Spacer()
                    Slider(
                        value: $settings.shortBreakDuration,
                        in: 10...60,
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
                            get: { settings.longBreakInterval / 60.0 },
                            set: { settings.longBreakInterval = $0 * 60.0 }
                        ),
                        in: 30...120,
                        step: 15
                    )
                    .frame(width: 140)
                    Text("\(Int(settings.longBreakInterval / 60)) min")
                        .frame(width: 55, alignment: .trailing)
                }

                HStack {
                    Text("Duration:")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { settings.longBreakDuration / 60.0 },
                            set: { settings.longBreakDuration = $0 * 60.0 }
                        ),
                        in: 2...15,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(settings.longBreakDuration / 60)) min")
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
                            get: { settings.idleThreshold / 60.0 },
                            set: { settings.idleThreshold = $0 * 60.0 }
                        ),
                        in: 1...10,
                        step: 1
                    )
                    .frame(width: 140)
                    Text("\(Int(settings.idleThreshold / 60)) min")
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

    // MARK: - Appearance & Sound Tab
    private var appearanceTab: some View {
        Form {
            Section(header: Text("Ambient Break Visual").font(.headline)) {
                Picker("Visual Style", selection: $settings.ambientVisual) {
                    Text("Apple Liquid Glass").tag("liquid-glass")
                    Text("Aurora Glow").tag("aurora")
                    Text("Flowing Waves").tag("waves")
                    Text("Fireflies").tag("fireflies")
                    Text("Minimal Frosted Glass").tag("minimal")
                }
                .pickerStyle(.menu)
            }

            Divider()

            Section(header: Text("Audio Effects").font(.headline)) {
                Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)

                if settings.soundEnabled {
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

                    HStack {
                        Text("Volume:")
                        Spacer()
                        Slider(value: $settings.soundVolume, in: 0.1...1.0)
                            .frame(width: 160)
                    }

                    HStack(spacing: 12) {
                        Button("Preview Start Sound") {
                            AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme)
                        }

                        Button("Preview End Sound") {
                            AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme)
                        }
                    }
                    .padding(.top, 6)
                }
            }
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
                                get: { settings.blinkReminderInterval / 60.0 },
                                set: { settings.blinkReminderInterval = $0 * 60.0 }
                            ),
                            in: 2...15,
                            step: 1
                        )
                        .frame(width: 140)
                        Text("\(Int(settings.blinkReminderInterval / 60)) min")
                            .frame(width: 55, alignment: .trailing)
                    }

                    Button("Preview Blink Reminder") {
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
                                get: { settings.postureReminderInterval / 60.0 },
                                set: { settings.postureReminderInterval = $0 * 60.0 }
                            ),
                            in: 5...30,
                            step: 5
                        )
                        .frame(width: 140)
                        Text("\(Int(settings.postureReminderInterval / 60)) min")
                            .frame(width: 55, alignment: .trailing)
                    }

                    Button("Preview Posture Reminder") {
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
                // Eye Score Circular Badge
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
