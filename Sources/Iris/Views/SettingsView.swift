import SwiftUI

public enum SettingsSidebarSection: String, CaseIterable, Identifiable {
    case general = "General"
    case screenBreaks = "Screen Breaks"
    case plannedBreaks = "Planned Breaks"
    case smartPause = "Smart Pause"
    case wellness = "Wellness Reminders"
    case stats = "Stats"
    case lockScreen = "Lock Screen"
    case sounds = "Sounds"
    case about = "About"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .screenBreaks: return "leaf.fill"
        case .plannedBreaks: return "calendar.badge.clock"
        case .smartPause: return "pause.circle.fill"
        case .wellness: return "heart.fill"
        case .stats: return "chart.bar.xaxis"
        case .lockScreen: return "lock.fill"
        case .sounds: return "speaker.wave.3.fill"
        case .about: return "info.circle.fill"
        }
    }

    public var badgeColor: Color {
        switch self {
        case .general, .screenBreaks, .plannedBreaks, .smartPause, .wellness, .stats:
            return PlayfulColor.primary
        case .lockScreen, .sounds:
            return PlayfulColor.secondary
        case .about:
            return PlayfulColor.skyBlue
        }
    }
}

public enum StatsSubTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case overall = "Overall Score"
    case monthly = "Month's Report"

    public var id: String { rawValue }
}

final class SettingsViewModel: ObservableObject {
    public static let shared = SettingsViewModel()

    @Published var selectedSection: SettingsSidebarSection = .screenBreaks
    @Published var selectedStatsSubTab: StatsSubTab = .today
    @Published var selectedReportMonthDate: Date = Date()
    @Published var isAddingPlannedBreak: Bool = false
    @Published var newPlannedBreakName: String = "Gym"
    @Published var newPlannedBreakTime: String = "11:15"
    @Published var newPlannedBreakDuration: Int = 60
    @Published var newPlannedBreakDays: [Int] = [1, 2, 3, 4, 5]
    @Published var newPlannedBreakIcon: String = "dumbbell.fill"
    @Published var showCustomizeBreakScreen: Bool = false

    // Edit Planned Break state
    @Published var editingPlannedBreakId: UUID? = nil
    @Published var editPlannedBreakName: String = ""
    @Published var editPlannedBreakTime: String = "13:00"
    @Published var editPlannedBreakDuration: Int = 30
    @Published var editPlannedBreakDays: [Int] = [1, 2, 3, 4, 5, 6, 7]
    @Published var editPlannedBreakIcon: String = "cup.and.saucer.fill"
    @Published var testMascotMood: MascotMood = .encouraging
    @Published var testEmoteKind: String? = "stretch"
    @Published var columnVisibility: NavigationSplitViewVisibility = .all
    @Published var benchPetReaction: String? = nil
    @Published var isBenchPetCelebrating: Bool = false
    @Published var showingRankChart: Bool = false
    private var benchPetResetWork: DispatchWorkItem?

    func triggerBenchPet(character: MascotCharacter, eyeScore: Int, streakDays: Int) {
        guard AppSettings.shared.companionEnabled else {
            benchPetReaction = nil
            isBenchPetCelebrating = false
            return
        }
        HapticFeedbackService.shared.buttonTap()
        AudioPlayerService.shared.playTactilePop()
        benchPetReaction = ContextualCopyEngine.shared.petReaction(character: character, eyeScore: eyeScore, streakDays: streakDays)
        isBenchPetCelebrating = true
        benchPetResetWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) {
                self?.isBenchPetCelebrating = false
                self?.benchPetReaction = nil
            }
        }
        benchPetResetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    func startEditing(plannedBreak: PlannedBreak) {
        editingPlannedBreakId = plannedBreak.id
        editPlannedBreakName = plannedBreak.name
        editPlannedBreakTime = plannedBreak.timeString
        editPlannedBreakDuration = plannedBreak.durationMinutes
        editPlannedBreakDays = plannedBreak.repeatDays
        editPlannedBreakIcon = plannedBreak.icon
        isAddingPlannedBreak = false
    }

    func cancelEditing() {
        editingPlannedBreakId = nil
    }

    func saveEditing(settings: AppSettings) {
        guard let id = editingPlannedBreakId,
              let index = settings.plannedBreaks.firstIndex(where: { $0.id == id }) else {
            editingPlannedBreakId = nil
            return
        }

        let trimmed = editPlannedBreakTime.trimmingCharacters(in: .whitespacesAndNewlines)
        let regex = try? NSRegularExpression(pattern: "^([01]?[0-9]|2[0-3]):[0-5][0-9]$")
        let isValid = regex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: trimmed.utf16.count)) != nil
        let formattedTime = isValid ? (trimmed.count == 4 ? "0" + trimmed : trimmed) : "13:00"

        var updated = settings.plannedBreaks[index]
        updated.name = editPlannedBreakName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Planned Break" : editPlannedBreakName
        updated.timeString = formattedTime
        updated.durationMinutes = max(1, editPlannedBreakDuration)
        updated.repeatDays = editPlannedBreakDays.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : editPlannedBreakDays
        updated.icon = editPlannedBreakIcon

        settings.plannedBreaks[index] = updated
        editingPlannedBreakId = nil
    }

    func saveNewPlannedBreak(settings: AppSettings) {
        let trimmed = newPlannedBreakTime.trimmingCharacters(in: .whitespacesAndNewlines)
        let regex = try? NSRegularExpression(pattern: "^([01]?[0-9]|2[0-3]):[0-5][0-9]$")
        let isValid = regex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: trimmed.utf16.count)) != nil
        let formattedTime = isValid ? (trimmed.count == 4 ? "0" + trimmed : trimmed) : "13:00"

        let newPB = PlannedBreak(
            name: newPlannedBreakName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Planned Break" : newPlannedBreakName,
            timeString: formattedTime,
            durationMinutes: max(1, newPlannedBreakDuration),
            repeatDays: newPlannedBreakDays.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : newPlannedBreakDays,
            icon: newPlannedBreakIcon
        )
        settings.plannedBreaks.append(newPB)
        isAddingPlannedBreak = false
    }
}

public struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @ObservedObject var wellness = WellnessManager.shared
    @ObservedObject var launchManager = LaunchAtLoginManager.shared
    @ObservedObject var lockScreenWidget = LockScreenWidgetController.shared
    @ObservedObject var glowController = ScreenEdgeGlowController.shared
    @ObservedObject var notchController = NotchWhisperController.shared
    @ObservedObject var videoDetector = VideoPlaybackDetector.shared
    @ObservedObject var vm: SettingsViewModel

    public init() {
        self.vm = SettingsViewModel.shared
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $vm.columnVisibility) {
            sidebarView
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 250)
        } detail: {
            detailContent
                .frame(minWidth: 460, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(width: 760, height: 650)
    }

    // MARK: - Sidebar
    private var sidebarView: some View {
        List(selection: $vm.selectedSection) {
            Section(header: Text("General").font(.caption).foregroundColor(.secondary)) {
                sidebarRow(for: .general)
            }

            Section(header: Text("Focus & Wellbeing").font(.caption).foregroundColor(.secondary)) {
                sidebarRow(for: .screenBreaks)
                sidebarRow(for: .plannedBreaks)
                sidebarRow(for: .smartPause)
                sidebarRow(for: .wellness)
                sidebarRow(for: .stats)
            }

            Section(header: Text("Behavior & Feedback").font(.caption).foregroundColor(.secondary)) {
                sidebarRow(for: .lockScreen)
                sidebarRow(for: .sounds)
            }

            Section(header: Text("Iris").font(.caption).foregroundColor(.secondary)) {
                sidebarRow(for: .about)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider()
                    .opacity(0.35)
                BuyMeACoffeeButton(style: .sidebarCompact)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
            }
            .background(.ultraThinMaterial)
        }
    }

    private func sidebarRow(for section: SettingsSidebarSection) -> some View {
        NavigationLink(value: section) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(section.badgeColor)
                        .frame(width: 22, height: 22)

                    Image(systemName: section.icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }

                Text(section.rawValue)
                    .font(.system(size: 13, weight: .regular))
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Detail Content Switcher
    @ViewBuilder
    private var detailContent: some View {
        switch vm.selectedSection {
        case .screenBreaks:
            screenBreaksDetail
        case .plannedBreaks:
            plannedBreaksDetail
        case .wellness:
            wellnessDetail
        case .lockScreen:
            lockScreenDetail
        case .smartPause:
            smartPauseDetail
        case .sounds:
            soundsDetail
        case .stats:
            statsDetail
        case .general:
            generalDetail
        case .about:
            aboutDetail
        }
    }

    // MARK: - Card Container
    private func settingsCard<Content: View>(
        icon: String? = nil,
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.teal)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
            }

            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - 1. Screen Breaks Detail
    @ViewBuilder
    private var screenBreaksDetail: some View {
        if vm.showCustomizeBreakScreen {
            customizeBreakScreenView
        } else {
            mainScreenBreaksView
        }
    }

    private var mainScreenBreaksView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Header (matches Screenshot: leaf icon in pink badge + Screen Breaks)
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                            .frame(width: 24, height: 24)

                        Image(systemName: "leaf.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                    }

                    Text("Screen Breaks")
                        .font(.title3.bold())
                }

                // General Section
                settingsCard(title: "General") {
                    // Show breaks after
                    HStack {
                        Text("Show breaks after")
                            .font(.system(size: 13))

                        Spacer()

                        HStack(spacing: 8) {
                            Picker("", selection: Binding(
                                get: {
                                    switch Int(settings.shortBreakInterval.rounded()) {
                                    case 1200: return "20m"
                                    case 1500: return "25m"
                                    case 1800: return "30m"
                                    default: return "custom"
                                    }
                                },
                                set: { preset in
                                    switch preset {
                                    case "20m": settings.shortBreakInterval = 1200
                                    case "25m": settings.shortBreakInterval = 1500
                                    case "30m": settings.shortBreakInterval = 1800
                                    default: break
                                    }
                                }
                            )) {
                                Text("Custom").tag("custom")
                                Text("20 min").tag("20m")
                                Text("25 min").tag("25m")
                                Text("30 min").tag("30m")
                            }
                            .labelsHidden()
                            .frame(width: 90)

                            HStack(spacing: 4) {
                                Text("\(Int(settings.shortBreakInterval / 3600)) H")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                Stepper("", value: Binding(
                                    get: { Int(settings.shortBreakInterval / 3600) },
                                    set: { newHours in
                                        let currentMins = Int((settings.shortBreakInterval.truncatingRemainder(dividingBy: 3600)) / 60)
                                        settings.shortBreakInterval = TimeInterval(max(0, newHours) * 3600 + max(1, currentMins) * 60)
                                    }
                                ), in: 0...12)
                                .labelsHidden()

                                Text("\(Int((settings.shortBreakInterval.truncatingRemainder(dividingBy: 3600)) / 60)) M")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                Stepper("", value: Binding(
                                    get: { Int((settings.shortBreakInterval.truncatingRemainder(dividingBy: 3600)) / 60) },
                                    set: { newMins in
                                        let currentHours = Int(settings.shortBreakInterval / 3600)
                                        settings.shortBreakInterval = TimeInterval(currentHours * 3600 + max(1, newMins) * 60)
                                    }
                                ), in: 1...59)
                                .labelsHidden()
                            }

                            Text("of focused screen time")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider().padding(.vertical, 2)

                    // Break duration
                    HStack {
                        Text("Break duration")
                            .font(.system(size: 13))

                        Spacer()

                        Picker("", selection: $settings.shortBreakDuration) {
                            Text("15 seconds").tag(15.0)
                            Text("20 seconds").tag(20.0)
                            Text("30 seconds").tag(30.0)
                            Text("45 seconds").tag(45.0)
                            Text("1 minute").tag(60.0)
                            Text("2 minutes").tag(120.0)
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }

                    Divider().padding(.vertical, 2)

                    // Customize break screen row
                    Button(action: {
                        vm.showCustomizeBreakScreen = true
                    }) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                                    .frame(width: 22, height: 22)
                                Image(systemName: "paintpalette.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Customize break screen")
                                    .font(.system(size: 13))
                                    .foregroundColor(.primary)
                                Text("Background style, textures & ambient visuals")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text(settings.breakStyle == "splitScreen" ? "Split screen (\(settings.screenTexture.capitalized))" : "Liquid Glass (\(settings.ambientVisual.capitalized))")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.vertical, 2)

                    // Long breaks row
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                                .frame(width: 22, height: 22)
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        Text("Long breaks")
                            .font(.system(size: 13))

                        Spacer()

                        Text("Every \(Int(settings.longBreakInterval / 60)) min · \(Int(settings.longBreakDuration / 60)) min long break")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    Divider().padding(.vertical, 2)

                    // Pause background media during breaks
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                                .frame(width: 22, height: 22)
                            Image(systemName: "pause.rectangle.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pause background media on break")
                                .font(.system(size: 13))
                                .foregroundColor(.primary)
                            Text("Pause YouTube, video players, and music during 20s Look Away, and resume when done")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: $settings.pauseMediaOnBreak)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.pauseMediaOnBreak.toggle()
                    }

                    Divider().padding(.vertical, 2)

                    // Auto-mute sound when video is playing
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                                .frame(width: 22, height: 22)
                            Image(systemName: "speaker.slash.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Auto-mute sound when video is playing")
                                .font(.system(size: 13))
                                .foregroundColor(.primary)
                            Text("Silences break chimes and reminder audio while watching movies or video streams")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: $settings.autoMuteSoundWhenVideoPlaying)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.autoMuteSoundWhenVideoPlaying.toggle()
                    }
                }

                // Notch Whisper Section
                notchWhisperSettingsCard

                // Screen Edge Glow Warning Section
                settingsCard(title: "Screen Edge Glow Warning") {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.teal)
                                .frame(width: 22, height: 22)
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Screen edge glow warning")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.primary)
                            Text("Pulse an ambient cyan glow around the display edges before a break begins")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: $settings.screenEdgeGlowEnabled)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.screenEdgeGlowEnabled.toggle()
                    }

                    if settings.screenEdgeGlowEnabled {
                        Divider().padding(.vertical, 2)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Warning lead time")
                                    .font(.system(size: 13))
                                Text("Start border glow ahead of each scheduled break")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Picker("", selection: $settings.screenEdgeGlowLeadTime) {
                                Text("5 seconds before").tag(5)
                                Text("10 seconds before").tag(10)
                                Text("15 seconds before").tag(15)
                                Text("20 seconds before").tag(20)
                                Text("30 seconds before (Default)").tag(30)
                                Text("45 seconds before").tag(45)
                                Text("1 minute before").tag(60)
                                Text("90 seconds before").tag(90)
                                Text("2 minutes before").tag(120)
                            }
                            .labelsHidden()
                            .frame(width: 195)
                        }

                        Divider().padding(.vertical, 2)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Preview border glow")
                                    .font(.system(size: 13))
                                Text("Test how the ambient edge glow appears on your display")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Button(action: {
                                if glowController.isPreviewing {
                                    glowController.cancelPreview()
                                } else {
                                    glowController.previewGlow(duration: 4.0)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: glowController.isPreviewing ? "stop.fill" : "play.fill")
                                    Text(glowController.isPreviewing ? "Hide Preview" : "Preview Glow")
                                }
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(glowController.isPreviewing ? .red : .teal)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(glowController.isPreviewing ? Color.red.opacity(0.12) : Color.teal.opacity(0.12))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Break Enforcement Section (Screenshot 2: Casual, Balanced, Hardcore)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Break enforcement")
                        .font(.system(size: 13, weight: .semibold))

                    HStack(spacing: 14) {
                        // Casual Card
                        enforcementCard(
                            level: .gentle,
                            title: "Casual",
                            subtitle: "Skip anytime",
                            gradientColors: [Color(red: 0.60, green: 0.28, blue: 0.38), Color(red: 0.85, green: 0.45, blue: 0.30)],
                            icon: "forward.fill",
                            isSelected: settings.discipline == .gentle
                        )

                        // Balanced Card
                        enforcementCard(
                            level: .firm,
                            title: "Balanced",
                            subtitle: "Skip after a pause",
                            gradientColors: [Color(red: 0.50, green: 0.22, blue: 0.48), Color(red: 0.85, green: 0.48, blue: 0.28)],
                            icon: "circle",
                            isSelected: settings.discipline == .firm
                        )

                        // Hardcore Card
                        enforcementCard(
                            level: .strict,
                            title: "Hardcore",
                            subtitle: "No skips allowed",
                            gradientColors: [Color(red: 0.45, green: 0.18, blue: 0.28), Color(red: 0.75, green: 0.38, blue: 0.28)],
                            icon: "circle.slash",
                            isSelected: settings.discipline == .strict
                        )
                    }

                    HStack {
                        Text("Snoozes allowed per day")
                            .font(.system(size: 13))

                        Spacer()

                        HStack(spacing: 8) {
                            Text("\(settings.dailySnoozeLimit)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Stepper("", value: $settings.dailySnoozeLimit, in: 0...20)
                                .labelsHidden()
                        }
                    }
                    .padding(.top, 4)
                }

                // More Section
                settingsCard(title: "More") {
                    HStack {
                        Text("Double escape action on break screen")
                            .font(.system(size: 13))

                        Spacer()

                        Picker("", selection: $settings.doubleEscapeAction) {
                            Text("Snooze for 5 minutes").tag("snooze5m")
                            Text("Skip break").tag("skip")
                            Text("Do nothing").tag("none")
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }

                    Divider().padding(.vertical, 2)

                    Toggle("Let me \"End break\" early if nearly done", isOn: $settings.endBreakEarlyIfNearlyDone)
                        .font(.system(size: 13))

                    Divider().padding(.vertical, 2)

                    Toggle("Show guided breathing & focus halo on breaks", isOn: $settings.showBreathingGuide)
                        .font(.system(size: 13))
                }
            }
            .padding(24)
        }
    }

    private func enforcementCard(
        level: DisciplineLevel,
        title: String,
        subtitle: String,
        gradientColors: [Color],
        icon: String,
        isSelected: Bool
    ) -> some View {
        Button(action: {
            settings.discipline = level
        }) {
            VStack(spacing: 8) {
                // Gradient card with pill inside
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(
                            LinearGradient(
                                colors: gradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Inner Pill Button
                    HStack(spacing: 6) {
                        Image(systemName: icon)
                            .font(.system(size: 10, weight: .bold))
                        Text("Skip Break")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.2)))
                }
                .frame(height: 78)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                )

                // Label & description below card
                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Customize Break Screen View (Tactile Textures & Appearance)
    private var customizeBreakScreenView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Back Button & Header
                HStack(spacing: 12) {
                    Button(action: {
                        vm.showCustomizeBreakScreen = false
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Screen Breaks")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.teal)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button("▶ Show Preview") {
                        TimerManager.shared.triggerBreak(type: .shortBreak)
                    }
                    .buttonStyle(.borderedProminent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Customize Break Screen")
                        .font(.title3.bold())
                    Text("Choose the background style, tactile textures, and ambient effects for your 20-minute Look Away breaks.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                // Appearance & Break Style
                settingsCard(title: "Background Style") {
                    HStack {
                        Text("Break style")
                            .font(.system(size: 13))
                        Spacer()
                        Picker("", selection: $settings.breakStyle) {
                            Text("Split the screen ↕").tag("splitScreen")
                            Text("Apple Liquid Glass").tag("liquidGlass")
                        }
                        .labelsHidden()
                        .frame(width: 190)
                    }
                }

                // Ambient Visual Theme (when Apple Liquid Glass is selected)
                if settings.breakStyle == "liquidGlass" {
                    settingsCard(title: "Ambient Background") {
                        Picker("Theme", selection: $settings.ambientVisual) {
                            Text("Liquid Glass").tag("liquid-glass")
                            Text("Aurora").tag("aurora")
                            Text("Waves").tag("waves")
                            Text("Fireflies").tag("fireflies")
                            Text("Minimal").tag("minimal")
                        }
                        .pickerStyle(.segmented)
                    }
                }

                // Tactile Textures Selector (Split Screen)
                if settings.breakStyle == "splitScreen" {
                    settingsCard(title: "Texture") {
                        // Texture Cards Row (Linen, Leather, Cutting Mat, Brushed Metal)
                        HStack(spacing: 12) {
                            textureCard(id: "linen", title: "Linen") {
                                LinenTextureView()
                            }

                            textureCard(id: "leather", title: "Leather") {
                                LeatherTextureView(colorName: settings.textureColor)
                            }

                            textureCard(id: "cuttingmat", title: "Cutting Mat") {
                                CuttingMatTextureView(colorName: settings.textureColor)
                            }

                            textureCard(id: "brushedmetal", title: "Brushed Metal") {
                                BrushedMetalTextureView()
                            }
                        }
                        .frame(height: 80)

                        // Color variants for Leather & Cutting Mat
                        if settings.screenTexture == "leather" {
                            HStack(spacing: 12) {
                                Text("Color")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)

                                Spacer()

                                colorDot(name: "tan", color: Color(red: 0.62, green: 0.38, blue: 0.18))
                                colorDot(name: "black", color: Color(white: 0.15))
                                colorDot(name: "blue", color: Color(red: 0.15, green: 0.25, blue: 0.40))
                            }
                            .padding(.top, 4)
                        } else if settings.screenTexture == "cuttingmat" {
                            HStack(spacing: 12) {
                                Text("Color")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)

                                Spacer()

                                colorDot(name: "green", color: Color(red: 0.10, green: 0.28, blue: 0.22))
                                colorDot(name: "gray", color: Color(white: 0.20))
                                colorDot(name: "purple", color: Color(red: 0.28, green: 0.18, blue: 0.35))
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                // Notch Whisper
                notchWhisperSettingsCard

                // Screen Edge Glow Warning
                settingsCard(title: "Screen Edge Glow Warning") {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.teal)
                                .frame(width: 22, height: 22)
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Screen edge glow warning")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.primary)
                            Text("Pulse an ambient cyan glow around the display edges before a break begins")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: $settings.screenEdgeGlowEnabled)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.screenEdgeGlowEnabled.toggle()
                    }

                    if settings.screenEdgeGlowEnabled {
                        Divider().padding(.vertical, 2)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Warning lead time")
                                    .font(.system(size: 13))
                                Text("Start border glow ahead of each scheduled break")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Picker("", selection: $settings.screenEdgeGlowLeadTime) {
                                Text("5 seconds before").tag(5)
                                Text("10 seconds before").tag(10)
                                Text("15 seconds before").tag(15)
                                Text("20 seconds before").tag(20)
                                Text("30 seconds before (Default)").tag(30)
                                Text("45 seconds before").tag(45)
                                Text("1 minute before").tag(60)
                                Text("90 seconds before").tag(90)
                                Text("2 minutes before").tag(120)
                            }
                            .labelsHidden()
                            .frame(width: 195)
                        }

                        Divider().padding(.vertical, 2)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Preview border glow")
                                    .font(.system(size: 13))
                                Text("Test how the ambient edge glow appears on your display")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Button(action: {
                                if glowController.isPreviewing {
                                    glowController.cancelPreview()
                                } else {
                                    glowController.previewGlow(duration: 4.0)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: glowController.isPreviewing ? "stop.fill" : "play.fill")
                                    Text(glowController.isPreviewing ? "Hide Preview" : "Preview Glow")
                                }
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(glowController.isPreviewing ? .red : .teal)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(glowController.isPreviewing ? Color.red.opacity(0.12) : Color.teal.opacity(0.12))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    private func textureCard<V: View>(id: String, title: String, @ViewBuilder view: () -> V) -> some View {
        let isSelected = settings.screenTexture.lowercased() == id.lowercased()

        return Button(action: {
            settings.screenTexture = id
        }) {
            VStack(spacing: 6) {
                view()
                    .frame(height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isSelected ? Color(red: 0.95, green: 0.35, blue: 0.65) : Color.white.opacity(0.15), lineWidth: isSelected ? 2.5 : 1)
                    )

                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func colorDot(name: String, color: Color) -> some View {
        let isSelected = settings.textureColor.lowercased() == name.lowercased()

        return Button(action: {
            settings.textureColor = name
        }) {
            Circle()
                .fill(color)
                .frame(width: 18, height: 18)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color(red: 0.95, green: 0.35, blue: 0.65) : Color.white.opacity(0.3), lineWidth: isSelected ? 2.5 : 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Planned Breaks Detail
    private func daysSummary(_ days: [Int]) -> String {
        let sorted = days.sorted()
        if sorted == [1, 2, 3, 4, 5, 6, 7] {
            return "Every day"
        } else if sorted == [1, 2, 3, 4, 5] {
            return "Weekdays"
        } else if sorted == [6, 7] {
            return "Weekends"
        } else if days.isEmpty {
            return "Never"
        } else {
            let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
            let dayNames = sorted.compactMap { d -> String? in
                guard d >= 1 && d <= 7 else { return nil }
                return names[d - 1]
            }
            return dayNames.joined(separator: ", ")
        }
    }

    private var plannedBreaksDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Planned Breaks")
                        .font(.title3.bold())

                    Text("Planned breaks happen at fixed times you choose — like a lunch pause or an afternoon walk. They run independently of your focused screen time and replace nearby regular breaks.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineSpacing(2)
                }

                settingsCard(title: "Scheduled Breaks") {
                    ForEach($settings.plannedBreaks) { $pb in
                        VStack(spacing: 10) {
                            HStack(spacing: 12) {
                                Toggle("", isOn: $pb.isEnabled)
                                    .labelsHidden()

                                Image(systemName: pb.icon)
                                    .font(.system(size: 14))
                                    .frame(width: 24)
                                    .foregroundColor(.teal)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pb.name)
                                        .font(.system(size: 13, weight: .semibold))

                                    Text("\(pb.timeString) for \(pb.durationMinutes) mins • \(daysSummary(pb.repeatDays))")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                Button(action: {
                                    if vm.editingPlannedBreakId == pb.id {
                                        vm.cancelEditing()
                                    } else {
                                        vm.startEditing(plannedBreak: pb)
                                    }
                                }) {
                                    Image(systemName: "pencil")
                                        .font(.system(size: 12))
                                        .foregroundColor(vm.editingPlannedBreakId == pb.id ? .teal : .secondary)
                                        .padding(4)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(vm.editingPlannedBreakId == pb.id ? Color.teal.opacity(0.15) : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                                .help("Edit Break")

                                Button(action: {
                                    if let idx = settings.plannedBreaks.firstIndex(where: { $0.id == pb.id }) {
                                        settings.plannedBreaks.remove(at: idx)
                                    }
                                    if vm.editingPlannedBreakId == pb.id {
                                        vm.cancelEditing()
                                    }
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundColor(.red.opacity(0.7))
                                        .padding(4)
                                }
                                .buttonStyle(.plain)
                                .help("Delete Break")
                            }

                            if vm.editingPlannedBreakId == pb.id {
                                plannedBreakEditorCard(
                                    title: "Edit Break: \(pb.name)",
                                    name: $vm.editPlannedBreakName,
                                    time: $vm.editPlannedBreakTime,
                                    duration: $vm.editPlannedBreakDuration,
                                    days: $vm.editPlannedBreakDays,
                                    icon: $vm.editPlannedBreakIcon,
                                    saveButtonTitle: "Save Changes",
                                    onSave: {
                                        vm.saveEditing(settings: settings)
                                    },
                                    onCancel: {
                                        vm.cancelEditing()
                                    }
                                )
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        Divider()
                    }

                    if !vm.isAddingPlannedBreak {
                        Button("+ Add Planned Break") {
                            vm.cancelEditing()
                            vm.isAddingPlannedBreak = true
                        }
                        .padding(.top, 4)
                    }
                }

                if vm.isAddingPlannedBreak {
                    plannedBreakEditorCard(
                        title: "New Planned Break",
                        name: $vm.newPlannedBreakName,
                        time: $vm.newPlannedBreakTime,
                        duration: $vm.newPlannedBreakDuration,
                        days: $vm.newPlannedBreakDays,
                        icon: $vm.newPlannedBreakIcon,
                        saveButtonTitle: "Add Break",
                        onSave: {
                            vm.saveNewPlannedBreak(settings: settings)
                        },
                        onCancel: {
                            vm.isAddingPlannedBreak = false
                        }
                    )
                }
            }
            .padding(24)
        }
    }

    private func plannedBreakEditorCard(
        title: String,
        name: Binding<String>,
        time: Binding<String>,
        duration: Binding<Int>,
        days: Binding<[Int]>,
        icon: Binding<String>,
        saveButtonTitle: String,
        onSave: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.primary)

            // Name
            VStack(alignment: .leading, spacing: 4) {
                Text("Break Name:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("e.g. Lunch Break, Gym, Afternoon Walk", text: name)
                    .textFieldStyle(.roundedBorder)
            }

            // Time & Duration
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Starts At (24h):")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    TextField("13:00", text: time)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Duration:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    Picker("", selection: duration) {
                        Text("5 min").tag(5)
                        Text("10 min").tag(10)
                        Text("15 min").tag(15)
                        Text("20 min").tag(20)
                        Text("30 min").tag(30)
                        Text("45 min").tag(45)
                        Text("1 hour").tag(60)
                        Text("90 min").tag(90)
                        Text("2 hours").tag(120)
                    }
                    .labelsHidden()
                    .frame(width: 110)
                }
                Spacer()
            }

            // Icon Picker
            VStack(alignment: .leading, spacing: 6) {
                Text("Icon:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                let availableIcons = [
                    "dumbbell.fill",
                    "fork.knife",
                    "takeoutbag.and.cup.and.straw.fill",
                    "cup.and.saucer.fill",
                    "figure.walk",
                    "moon.fill",
                    "book.fill",
                    "brain.head.profile",
                    "heart.fill"
                ]

                HStack(spacing: 8) {
                    ForEach(availableIcons, id: \.self) { sym in
                        Button(action: {
                            icon.wrappedValue = sym
                        }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(icon.wrappedValue == sym ? Color.teal.opacity(0.2) : Color.white.opacity(0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(icon.wrappedValue == sym ? Color.teal : Color.white.opacity(0.1), lineWidth: 1)
                                    )
                                Image(systemName: sym)
                                    .font(.system(size: 13))
                                    .foregroundColor(icon.wrappedValue == sym ? .teal : .secondary)
                            }
                            .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Days of the Week
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Repeat on:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button("Every Day") {
                        days.wrappedValue = [1, 2, 3, 4, 5, 6, 7]
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.link)

                    Text("•").font(.system(size: 10)).foregroundColor(.secondary)

                    Button("Weekdays") {
                        days.wrappedValue = [1, 2, 3, 4, 5]
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.link)

                    Text("•").font(.system(size: 10)).foregroundColor(.secondary)

                    Button("Weekends") {
                        days.wrappedValue = [6, 7]
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.link)
                }

                let dayLabels = [
                    (1, "Mon"),
                    (2, "Tue"),
                    (3, "Wed"),
                    (4, "Thu"),
                    (5, "Fri"),
                    (6, "Sat"),
                    (7, "Sun")
                ]

                HStack(spacing: 6) {
                    ForEach(dayLabels, id: \.0) { num, label in
                        let isSelected = days.wrappedValue.contains(num)
                        Button(action: {
                            if isSelected {
                                days.wrappedValue.removeAll { $0 == num }
                            } else {
                                days.wrappedValue.append(num)
                                days.wrappedValue.sort()
                            }
                        }) {
                            Text(label)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(isSelected ? Color.teal.opacity(0.25) : Color.white.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(isSelected ? Color.teal : Color.white.opacity(0.1), lineWidth: 1)
                                )
                                .foregroundColor(isSelected ? .teal : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Buttons
            HStack(spacing: 10) {
                Spacer()
                Button("Cancel", action: onCancel)
                Button(saveButtonTitle, action: onSave)
                    .buttonStyle(.borderedProminent)
            }
            .padding(.top, 4)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(NSColor.controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - 3. Wellness Reminders & Animation Styles (The User's Core Request)
    private var wellnessDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Wellness Reminders & Animations")
                        .font(.title3.bold())

                    Text("Customize your micro-habits and choose the exact physical animation style for floating reminders.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                // 3-Style Reminder Animation Selector (Glass Pill, Glass Orb, Mascot Card)
                settingsCard(title: "Reminder Animation Style") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            ForEach(ReminderAnimationStyle.allCases) { style in
                                reminderStyleTile(style: style)
                            }
                        }

                        Divider().opacity(0.35)

                        Toggle(isOn: $settings.holdToConfirmEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hold to confirm")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Require pressing and holding the circular confirm button briefly instead of clicking once (used by Glass Pill)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .toggleStyle(.switch)

                        Divider().opacity(0.35)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Glass Orb palette")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Uses your Iris color theme by default, or switch to Reference for side-by-side comparison")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Picker("", selection: $settings.orbColorPreset) {
                                ForEach(OrbColorPreset.allCases) { preset in
                                    Text(preset.title).tag(preset)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 196)
                        }

                        Toggle(isOn: $settings.orbPopHapticEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Orb pop haptic tick")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Play a subtle trackpad tick as the orb pops in (respects Trackpad Haptics)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .toggleStyle(.switch)
                        .disabled(!settings.trackpadHapticsEnabled)

                        Divider().opacity(0.35)

                        let currentMetrics = WellnessPopupMetrics(scale: settings.wellnessPopupScale)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Popup size")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                Text("\(Int(round(settings.wellnessPopupScale * 100)))% · \(Int(round(currentMetrics.orbDiameter)))pt orb · \(Int(round(currentMetrics.cardWidth)))pt card")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(.teal)
                            }

                            HStack(spacing: 10) {
                                Image(systemName: "square")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)

                                Slider(
                                    value: $settings.wellnessPopupScale,
                                    in: WellnessPopupMetrics.minScale...WellnessPopupMetrics.maxScale,
                                    step: 0.05
                                )

                                Image(systemName: "square")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.secondary)

                                if abs(settings.wellnessPopupScale - 1.0) > 0.01 {
                                    Button("Reset") {
                                        settings.wellnessPopupScale = 1.0
                                    }
                                    .font(.system(size: 11, weight: .medium))
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("On-screen time")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                let secs = Int(round(settings.wellnessPopupDuration))
                                Text(secs == 3 ? "3s (Storyboard)" : "\(secs)s")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(.teal)
                            }

                            HStack(spacing: 10) {
                                Image(systemName: "timer")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)

                                Text("1s")
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)

                                Slider(
                                    value: $settings.wellnessPopupDuration,
                                    in: WellnessPopupMetrics.minDuration...WellnessPopupMetrics.maxDuration,
                                    step: 1.0
                                )

                                Text("30s")
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                            }

                            Text("How long reminders and previews stay before playing the closing animation (pauses while hovered)")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Divider().opacity(0.35)

                        // Quick Test Strip for All 5 Actions
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Preview popup in \(settings.reminderStyle.title):")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                Button("✨ All 5 Popups") {
                                    wellness.triggerAllRemindersPreview()
                                }
                                Button("💧 Water") {
                                    wellness.triggerWaterReminder(isPreview: true)
                                }
                                Button("🧘 Posture") {
                                    wellness.triggerPostureReminder(isPreview: true)
                                }
                                Button("👁️ Blink") {
                                    wellness.triggerBlinkReminder(isPreview: true)
                                }
                                Button("🤸 Stretch") {
                                    wellness.triggerStretchReminder(isPreview: true)
                                }
                                Button("🌬️ Breath") {
                                    wellness.triggerDeepBreathReminder(isPreview: true)
                                }
                            }
                        }
                    }
                }

                // Popup Screen Position (Vertical & Horizontal Sliders)
                popupPositionCard

                // Pure SwiftUI Canvas & Spring Motion Studio (zero fake external libraries)
                settingsCard(title: "SwiftUI Motion & Animation Preview") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("All reminder animations use native SwiftUI Canvas, Shapes & springs with zero idle CPU usage while hidden:")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        HStack(spacing: 16) {
                            // Code-Drawn Canvas Blink Preview
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerBlinkReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Color(red: 0.08, green: 0.09, blue: 0.12))
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "blink", size: 22, tintColor: .white)
                                        )
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Orb Eyes Blink")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Code-Drawn Water Wobble Preview
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerWaterReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Color(red: 0.08, green: 0.09, blue: 0.12))
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "water", size: 22, tintColor: PlayfulColor.skyBlue)
                                        )
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Water Droplet")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Breathing Concentric Pulse Preview
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerDeepBreathReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Color(red: 0.08, green: 0.09, blue: 0.12))
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "breath", size: 22, tintColor: .teal)
                                        )
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Breath Pulse")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // SwiftUI Posture / Stretch Lift Preview
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerStretchReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Color(red: 0.08, green: 0.09, blue: 0.12))
                                        .frame(width: 54, height: 54)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "stretch", size: 22, tintColor: .orange)
                                        )
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Stretch Motion")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.vertical, 6)
                    }
                }

                // Reminders
                settingsCard(title: "Hydration: Drink Water") {
                    Toggle("Remind me to drink some water", isOn: $settings.waterReminderEnabled)
                    if settings.waterReminderEnabled {
                        HStack {
                            Text("Remind every")
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.waterReminderInterval / 60.0) },
                                    set: { settings.waterReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 10...90,
                                step: 5
                            )
                            .frame(width: 140)
                            Text("\(Int(ceil(settings.waterReminderInterval / 60))) min")
                                .frame(width: 50, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Hydration Popup") {
                                wellness.triggerWaterReminder(isPreview: true)
                            }
                            .font(.system(size: 11))
                        }
                    }
                }

                settingsCard(title: "Posture: Stretch & Align") {
                    Toggle("Remind me to check posture", isOn: $settings.postureReminderEnabled)
                    if settings.postureReminderEnabled {
                        HStack {
                            Text("Remind every")
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.postureReminderInterval / 60.0) },
                                    set: { settings.postureReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 5...60,
                                step: 5
                            )
                            .frame(width: 140)
                            Text("\(Int(ceil(settings.postureReminderInterval / 60))) min")
                                .frame(width: 50, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Posture Popup") {
                                wellness.triggerPostureReminder(isPreview: true)
                            }
                            .font(.system(size: 11))
                        }
                    }
                }

                settingsCard(title: "Vision: Blink & Rest Eyes") {
                    Toggle("Remind me to blink periodically", isOn: $settings.blinkReminderEnabled)
                    if settings.blinkReminderEnabled {
                        HStack {
                            Text("Remind every")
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
                                .frame(width: 50, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Blink Popup") {
                                wellness.triggerBlinkReminder(isPreview: true)
                            }
                            .font(.system(size: 11))
                        }
                    }
                }

                settingsCard(title: "Stand & Move: Full Body Stretch") {
                    Toggle("Remind me to stand and stretch", isOn: $settings.stretchReminderEnabled)
                    if settings.stretchReminderEnabled {
                        HStack {
                            Text("Remind every")
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.stretchReminderInterval / 60.0) },
                                    set: { settings.stretchReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 15...120,
                                step: 5
                            )
                            .frame(width: 140)
                            Text("\(Int(ceil(settings.stretchReminderInterval / 60))) min")
                                .frame(width: 50, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Stretch Popup") {
                                wellness.triggerStretchReminder(isPreview: true)
                            }
                            .font(.system(size: 11))
                        }
                    }
                }

                settingsCard(title: "Breath & Mind: Deep Breathing") {
                    Toggle("Remind me to take deep breaths", isOn: $settings.deepBreathReminderEnabled)
                    if settings.deepBreathReminderEnabled {
                        HStack {
                            Text("Remind every")
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { max(1, settings.deepBreathReminderInterval / 60.0) },
                                    set: { settings.deepBreathReminderInterval = max(1, $0) * 60.0 }
                                ),
                                in: 5...60,
                                step: 5
                            )
                            .frame(width: 140)
                            Text("\(Int(ceil(settings.deepBreathReminderInterval / 60))) min")
                                .frame(width: 50, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button("▶ Preview Deep Breath Popup") {
                                wellness.triggerDeepBreathReminder(isPreview: true)
                            }
                            .font(.system(size: 11))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    private func reminderStyleTile(style: ReminderAnimationStyle) -> some View {
        let isSelected = settings.reminderStyle == style

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            settings.reminderStyle = style
        }) {
            VStack(spacing: 8) {
                reminderStyleMiniaturePreview(style: style)
                    .frame(height: 36)

                VStack(spacing: 2) {
                    Text(style.title)
                        .font(.system(size: 12, weight: isSelected ? .bold : .semibold, design: .rounded))
                        .foregroundColor(isSelected ? .primary : .secondary)
                    Text(style.subtitle)
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 88)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(isSelected ? 0.92 : 0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.teal : Color.white.opacity(0.14), lineWidth: isSelected ? 2.0 : 1.0)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func reminderStyleMiniaturePreview(style: ReminderAnimationStyle) -> some View {
        switch style {
        case .glassPill:
            HStack(spacing: 5) {
                Capsule(style: .continuous)
                    .fill(Color(red: 0.11, green: 0.13, blue: 0.16))
                    .frame(width: 68, height: 22)
                    .overlay(
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.white.opacity(0.88))
                                .frame(width: 5, height: 5)
                            Circle()
                                .fill(Color.white.opacity(0.88))
                                .frame(width: 5, height: 5)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.white.opacity(0.55))
                                .frame(width: 34, height: 4)
                        }
                    )
                    .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.75))

                Circle()
                    .fill(Color(red: 0.11, green: 0.13, blue: 0.16))
                    .frame(width: 20, height: 20)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 0.75))
            }

        case .glassOrb:
            let miniPalette = OrbVisualPalette.resolve(
                preset: settings.orbColorPreset,
                colorTheme: settings.colorTheme,
                kind: "posture",
                reduceTransparency: false,
                increaseContrast: false
            )
            Circle()
                .fill(miniPalette.darkGlassOverlayColor.opacity(1.2))
                .frame(width: 31, height: 31)
                .overlay(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: miniPalette.orbGradientStops,
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            )
                        )
                        .frame(width: 24, height: 24)
                        .overlay(
                            MorphablePostureArrowShape(morphProgress: 1.0)
                                .stroke(miniPalette.iconInk, style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
                                .frame(width: 13, height: 13)
                        )
                )
                .overlay(Circle().stroke(Color.white.opacity(0.24), lineWidth: 0.75))
                .shadow(color: Color.black.opacity(0.25), radius: 3, y: 1.5)

        case .mascotCard:
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(red: 0.18, green: 0.20, blue: 0.24))
                .frame(width: 82, height: 26)
                .overlay(
                    HStack(spacing: 5) {
                        if settings.companionEnabled {
                            IrisMascotView(size: 16, mood: .idle, character: settings.activeMascot, actionKind: nil)
                                .frame(width: 18, height: 18)
                        } else {
                            Image(systemName: "eye.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.teal)
                        }
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(0.55))
                            .frame(width: 28, height: 4)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(settings.isPlayful ? Color.teal : Color.white.opacity(0.20))
                            .frame(width: 16, height: 10)
                    }
                    .padding(.horizontal, 5)
                )
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.75))
        }
    }

    // MARK: - Popup Position Card & Helpers
    @ViewBuilder
    private var popupPositionCard: some View {
        settingsCard(title: "Popup Screen Position") {
            VStack(alignment: .leading, spacing: 14) {
                // Vertical Position Slider
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Vertical position")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text(String(format: "%.1f%% from top", settings.wellnessVerticalPosition * 100))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.teal)
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "arrow.up.to.line")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        Slider(
                            value: $settings.wellnessVerticalPosition,
                            in: 0.02...0.90,
                            step: 0.0025,
                            onEditingChanged: { editing in
                                wellness.setPositionDragging(editing)
                            }
                        )

                        Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }

                Divider().padding(.vertical, 2)

                // Horizontal Position Slider
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Horizontal position")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text(horizontalPositionDescription(pos: settings.wellnessHorizontalPosition))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.teal)
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "arrow.left.to.line")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        Slider(
                            value: $settings.wellnessHorizontalPosition,
                            in: 0.05...0.95,
                            step: 0.01,
                            onEditingChanged: { editing in
                                wellness.setPositionDragging(editing)
                            }
                        )

                        Image(systemName: "arrow.right.to.line")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }

                Divider().padding(.vertical, 2)

                // Quick Actions: Preview Live and Reset to Default
                HStack(spacing: 12) {
                    Button(action: {
                        wellness.togglePreview()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: wellness.isPreviewActive ? "stop.fill" : "play.fill")
                            Text(wellness.isPreviewActive ? "Hide Popup Preview" : "Preview Popup Position")
                        }
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(wellness.isPreviewActive ? .red : .teal)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(wellness.isPreviewActive ? Color.red.opacity(0.12) : Color.teal.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button("Reset to Default (6.25% Top, Center)") {
                        settings.wellnessVerticalPosition = 0.0625
                        settings.wellnessHorizontalPosition = 0.50
                    }
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.secondary)
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func horizontalPositionDescription(pos: Double) -> String {
        let pct = Int(round(pos * 100))
        if pct == 50 {
            return "Center (50%)"
        } else if pct < 50 {
            let leftPct = Int(round((0.50 - pos) * 200))
            return "\(leftPct)% Left (\(pct)%)"
        } else {
            let rightPct = Int(round((pos - 0.50) * 200))
            return "\(rightPct)% Right (\(pct)%)"
        }
    }

    // MARK: - 4. Lock Screen Detail (Screenshots 6 & 7)
    private var lockScreenDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Lock Screen Widget")
                    .font(.title3.bold())

                // Interactive Live Preview matching Screenshot 6
                ZStack {
                    LinearGradient(
                        colors: [Color(red: 0.1, green: 0.1, blue: 0.4), Color(red: 0.2, green: 0.15, blue: 0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    VStack(spacing: 8) {
                        Text("21:52")
                            .font(.system(size: 42, weight: .light, design: .rounded))
                            .foregroundColor(.white)

                        // Floating countdown widget
                        HStack(spacing: 8) {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.white)
                            Text("Coffee break • 14:40")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.2)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    }
                }

                settingsCard(title: "Lock Screen Options") {
                    Toggle("Show break status on the lock screen", isOn: $settings.lockScreenWidgetEnabled)
                    Toggle("Liquid Glass effect", isOn: $settings.lockScreenLiquidGlass)
                    Toggle("Show over screen saver", isOn: $settings.lockScreenOverScreenSaver)

                    HStack {
                        Text("Vertical offset")
                        Spacer()
                        Slider(value: $settings.lockScreenVerticalOffset, in: -100...100)
                            .frame(width: 140)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Button(action: {
                            LockScreenWidgetController.shared.togglePreview()
                        }) {
                            HStack(spacing: 7) {
                                Image(systemName: lockScreenWidget.isPreviewActive ? "stop.fill" : "play.fill")
                                Text(lockScreenWidget.isPreviewActive ? "Hide Lock Screen Pill Preview" : "Test Lock Screen Pill Now")
                            }
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(lockScreenWidget.isPreviewActive ? .red : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(lockScreenWidget.isPreviewActive ? Color.red.opacity(0.12) : Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(lockScreenWidget.isPreviewActive ? Color.red.opacity(0.3) : Color.white.opacity(0.15), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        if lockScreenWidget.isPreviewActive {
                            Text("Preview is active on screen. Click the pill or the button above to hide (auto-closes in 6s).")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(24)
        }
    }

    // MARK: - 5. Smart Pause Detail
    private var smartPauseDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Smart Pause")
                    .font(.title3.bold())

                settingsCard(title: "Automatic Meeting & Presentation Detection") {
                    Toggle("Pause breaks when Camera or Mic is in use", isOn: $settings.pauseOnCameraMic)
                    Text("Auto-detects Zoom, Teams, Google Meet, FaceTime, Webex, and Slack, preventing overlay interruptions.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    Divider()

                    Toggle("Pause breaks during Screen Sharing or Recording", isOn: $settings.pauseOnScreenShare)
                    Text("Suppresses full-screen breaks when recording or presenting with OBS, QuickTime, or meeting software.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                settingsCard(title: "Background Media Control") {
                    Toggle("Pause background media during breaks", isOn: $settings.pauseMediaOnBreak)
                    Text("Automatically pauses YouTube, video streams, and audio playback when a 20s Look Away break starts, and resumes playback when the break ends.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    Divider()

                    Toggle("Auto-mute sound when video is playing", isOn: $settings.autoMuteSoundWhenVideoPlaying)
                    Text("Automatically silences Iris's alert chimes, tick sounds, and reminders whenever a movie or video is actively playing on screen (IINA, VLC, QuickTime, YouTube, Netflix).")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    Divider()

                    Toggle("Auto-mute video audio during breaks", isOn: $settings.autoMuteAudioOnBreak)
                    Text("Silences audio output during 20s breaks when video or media is playing on screen, and restores volume when done.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
            .padding(24)
        }
    }

    // MARK: - 6. Sounds Detail
    private var soundsDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Audio Effects & Trackpad Haptics")
                    .font(.title3.bold())

                settingsCard(title: "Chime Settings") {
                    Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)

                    if settings.soundEnabled {
                        Divider()

                        Toggle("Auto-mute sound when video is playing", isOn: $settings.autoMuteSoundWhenVideoPlaying)
                        Text("Silences Iris's break chimes, tick sounds, and reminders whenever video or media is actively playing on screen (IINA, VLC, QuickTime, YouTube, Netflix).")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        if videoDetector.isVideoPlaying {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color.teal)
                                    .frame(width: 7, height: 7)
                                Text("Video playing on screen (\(videoDetector.activeVideoAppName ?? "Active")) — sound auto-muted")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundColor(.teal)
                            }
                            .padding(.top, 2)
                        }

                        Divider()

                        Toggle("Play Sound When Break Starts", isOn: $settings.playStartSound)
                        Toggle("Play Sound When Break Ends", isOn: $settings.playEndSound)
                        Toggle("Playful celebration & milestone chimes", isOn: $settings.playfulSoundsEnabled)

                        Divider()

                        HStack {
                            Text("Sound Theme")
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
                        }

                        HStack {
                            Text("Volume")
                            Spacer()
                            Slider(value: $settings.soundVolume, in: 0.1...1.0)
                                .frame(width: 140)
                        }

                        HStack(spacing: 12) {
                            Text("Test:")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("▶ Start") { AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme, force: true) }
                            Button("▶ End") { AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme, force: true) }
                            Button("▶ Tick") { AudioPlayerService.shared.playTick() }
                        }
                    }
                }

                settingsCard(title: "Force Touch Trackpad Haptics") {
                    Toggle("Enable Trackpad Haptics", isOn: $settings.trackpadHapticsEnabled)
                    Text("Provides physical tactile feedback on your Mac trackpad when breaks start, finish, countdown, and when interacting with controls.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    if settings.trackpadHapticsEnabled {
                        Divider()

                        HStack(spacing: 12) {
                            Text("Test Haptics:")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("Click Tap") { HapticFeedbackService.shared.buttonTap() }
                            Button("Heartbeat Pulse") { HapticFeedbackService.shared.breakCompleted() }
                            Button("Countdown Tick") { HapticFeedbackService.shared.countdownTick() }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    // MARK: - 7. Stats Detail
    private var statsDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Statistics & Eye Health")
                            .font(.title3.bold())
                        Text("Screen health metrics, compliance benchmarks, and historical performance.")
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Picker("", selection: $vm.selectedStatsSubTab) {
                        ForEach(StatsSubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 320)
                }

                statsGaugeSpaceLayoutCard

                switch vm.selectedStatsSubTab {
                case .today:
                    todayStatsSection
                case .overall:
                    overallStatsSection
                case .monthly:
                    monthlyStatsSection
                }
            }
            .padding(24)
        }
    }

    // MARK: - Today Stats Sub-Section
    private var todayStatsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsCard(title: "Today's Eye Health Score") {
                HStack(spacing: 24) {
                    ZStack {
                        // Ring 1 Background (Outer: Screen Score)
                        Circle()
                            .stroke(Color.secondary.opacity(0.15), lineWidth: 7)
                            .frame(width: 86, height: 86)

                        // Ring 1 Trim (Violet: Screen Score)
                        Circle()
                            .trim(from: 0, to: stats.todayStats.hasEnoughScreenTime ? CGFloat(stats.todayStats.eyeScore) / 100.0 : 0.0)
                            .stroke(Color(red: 0.60, green: 0.35, blue: 0.90), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .frame(width: 86, height: 86)
                            .rotationEffect(.degrees(-90))

                        // Ring 2 Background (Middle: Break Compliance)
                        Circle()
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 4.5)
                            .frame(width: 68, height: 68)

                        // Ring 2 Trim (Amber: Break Compliance)
                        Circle()
                            .trim(from: 0, to: stats.todayStats.hasEnoughScreenTime ? CGFloat(stats.todayStats.breakComplianceRatio) : 0.0)
                            .stroke(Color(red: 0.98, green: 0.72, blue: 0.20), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                            .frame(width: 68, height: 68)
                            .rotationEffect(.degrees(-90))

                        // Ring 3 Background (Inner: Wellness Habits)
                        Circle()
                            .stroke(Color.secondary.opacity(0.10), lineWidth: 3.5)
                            .frame(width: 52, height: 52)

                        // Ring 3 Trim (Teal: Wellness Habits)
                        Circle()
                            .trim(from: 0, to: stats.todayStats.hasEnoughScreenTime ? CGFloat(stats.todayStats.wellnessRatio) : 0.0)
                            .stroke(Color(red: 0.10, green: 0.85, blue: 0.80), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 52, height: 52)
                            .rotationEffect(.degrees(-90))

                        if stats.todayStats.hasEnoughScreenTime {
                            Text("\(stats.todayStats.eyeScore)%")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        } else {
                            Text("--")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: stats.todayStats.indexLevel.iconName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(stats.todayStats.indexLevel.accentColor)

                            Text(stats.todayStats.indexLevel.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(stats.todayStats.indexLevel.accentColor)
                        }

                        Text(stats.todayStats.indexLevel.description)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)

                        if !stats.todayStats.hasEnoughScreenTime {
                            Text("Requires 15m screen time or 1 break to benchmark.")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(.orange)
                                .padding(.top, 2)
                        }
                    }
                }
            }

            settingsCard(title: "Today's Activity & Penalty Ledger") {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Text("Total Screen Time:").foregroundColor(.secondary)
                        Text(stats.todayStats.formattedWorkTime).bold()
                        Text("Continuous: \(Int(stats.todayStats.continuousWorkSeconds / 60))m (Max: \(Int(stats.todayStats.longestContinuousWorkSeconds / 60))m)").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Breaks Completed:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.breaksCompleted)").bold()
                        Text("+\(stats.todayStats.breaksCompleted * 3) pts recovery bonus").font(.system(size: 11)).foregroundColor(.teal)
                    }
                    GridRow {
                        Text("Breaks Snoozed:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.breaksSnoozed)").bold()
                        Text(stats.todayStats.breaksSnoozed > 1 ? "-\(max(0, stats.todayStats.breaksSnoozed - 1) * 2) pts (1 free)" : "0 pts (within 1 free snooze)").font(.system(size: 11)).foregroundColor(stats.todayStats.breaksSnoozed > 1 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("Advance Skips:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.advanceSkips)").bold()
                        Text(stats.todayStats.advanceSkips > 0 ? "-\(stats.todayStats.advanceSkips * 4) pts (-4 pts each)" : "0 pts").font(.system(size: 11)).foregroundColor(stats.todayStats.advanceSkips > 0 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("Prompt Skips:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.breaksSkipped)").bold()
                        Text(stats.todayStats.breaksSkipped > 0 ? "-\(stats.todayStats.breaksSkipped * 5) pts (-5 pts each)" : "0 pts").font(.system(size: 11)).foregroundColor(stats.todayStats.breaksSkipped > 0 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("Strain Overtime Intervals:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.overtimeIntervalsCount)").bold()
                        Text(stats.todayStats.overtimeIntervalsCount > 0 ? "-\(stats.todayStats.overtimeIntervalsCount * 2) pts (-2 pts per 15m)" : "0 pts").font(.system(size: 11)).foregroundColor(stats.todayStats.overtimeIntervalsCount > 0 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("Wellness Micro-habits:").foregroundColor(.secondary)
                        Text("\(stats.todayStats.wellnessCompleted)").bold()
                        Text("+\(stats.todayStats.wellnessCompleted) pts (+1 pt each)").font(.system(size: 11)).foregroundColor(.teal)
                    }
                }

                Divider().padding(.vertical, 4)

                HStack {
                    Text("Net Eye Health Score:")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Text("\(stats.todayStats.eyeScore)% (\(stats.todayStats.indexLevel.title))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(stats.todayStats.indexLevel.accentColor)
                }
            }

            scoreCalculationRulesCard

            settingsCard(title: "Score & Data Management") {
                VStack(spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset Today's Score")
                                .font(.system(size: 13, weight: .medium))
                            Text("Clears today's breaks, snoozes, skips, and resets today's benchmark to 100%.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            stats.resetTodayStats()
                        }) {
                            Text("Reset Today")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset All Scores & History")
                                .font(.system(size: 13, weight: .medium))
                            Text("Permanently erases all historical daily stats, monthly reports, and all-time scores.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            stats.resetAllStats()
                        }) {
                            Text("Reset All")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.red)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Overall Stats Sub-Section
    private var overallStatsSection: some View {
        let report = stats.overallReport()

        return VStack(alignment: .leading, spacing: 20) {
            settingsCard(title: "Overall Eye Health Score") {
                HStack(spacing: 24) {
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.15), lineWidth: 7)
                            .frame(width: 86, height: 86)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.overallScore) / 100.0)
                            .stroke(Color(red: 0.60, green: 0.35, blue: 0.90), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .frame(width: 86, height: 86)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 4.5)
                            .frame(width: 68, height: 68)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.breakComplianceRatio))
                            .stroke(Color(red: 0.98, green: 0.72, blue: 0.20), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                            .frame(width: 68, height: 68)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(Color.secondary.opacity(0.10), lineWidth: 3.5)
                            .frame(width: 52, height: 52)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.wellnessRatio))
                            .stroke(Color(red: 0.10, green: 0.85, blue: 0.80), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 52, height: 52)
                            .rotationEffect(.degrees(-90))

                        Text("\(report.overallScore)%")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: report.overallIndexLevel.iconName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(report.overallIndexLevel.accentColor)

                            Text(report.overallIndexLevel.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(report.overallIndexLevel.accentColor)
                        }

                        Text("Your cumulative screen health score across all \(report.totalDaysTracked) tracked day\(report.totalDaysTracked == 1 ? "" : "s").")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)

                        HStack(spacing: 12) {
                            Label("\(Int((report.breakComplianceRatio * 100).rounded()))% Compliance", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.teal)
                            Label("\(report.totalBreaksCompleted) Breaks Completed", systemImage: "cup.and.saucer.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 2)
                    }
                }
            }

            settingsCard(title: "All-Time Health & Activity Summary") {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Text("Total Days Tracked:").foregroundColor(.secondary)
                        Text("\(report.totalDaysTracked) days").bold()
                        Text("Active screen time monitoring history").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Cumulative Screen Time:").foregroundColor(.secondary)
                        Text(report.formattedTotalWorkTime).bold()
                        Text("Daily Avg: \(report.averageDailyScreenTime)").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("All-Time Breaks Completed:").foregroundColor(.secondary)
                        Text("\(report.totalBreaksCompleted)").bold()
                        Text("+\(report.totalBreaksCompleted * 3) pts total recovery bonus").font(.system(size: 11)).foregroundColor(.teal)
                    }
                    GridRow {
                        Text("All-Time Breaks Snoozed:").foregroundColor(.secondary)
                        Text("\(report.totalBreaksSnoozed)").bold()
                        Text("\(report.totalBreaksSnoozed) total snooze delays").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("All-Time Skips (Prompt + Advance):").foregroundColor(.secondary)
                        Text("\(report.totalBreaksSkipped + report.totalAdvanceSkips)").bold()
                        Text("\(report.totalBreaksSkipped) prompt skips, \(report.totalAdvanceSkips) advance skips").font(.system(size: 11)).foregroundColor(report.totalBreaksSkipped + report.totalAdvanceSkips > 0 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("All-Time Wellness Micro-habits:").foregroundColor(.secondary)
                        Text("\(report.totalWellnessCompleted)").bold()
                        Text("+\(report.totalWellnessCompleted) pts micro-habit wellness credits").font(.system(size: 11)).foregroundColor(.teal)
                    }
                }

                Divider().padding(.vertical, 4)

                HStack {
                    Text("Overall Net Health Score:")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Text("\(report.overallScore)% (\(report.overallIndexLevel.title))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(report.overallIndexLevel.accentColor)
                }
            }

            scoreCalculationRulesCard

            settingsCard(title: "Score & Data Management") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reset All Scores & History")
                            .font(.system(size: 13, weight: .medium))
                        Text("Permanently erases all historical daily stats, monthly reports, and all-time scores.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        stats.resetAllStats()
                    }) {
                        Text("Reset All")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.red)
                    }
                }
            }
        }
    }

    // MARK: - Monthly Stats Sub-Section
    private var monthlyStatsSection: some View {
        let report = stats.monthlyReport(for: vm.selectedReportMonthDate)

        return VStack(alignment: .leading, spacing: 20) {
            // Month Selector Header Card
            settingsCard(title: "Month Selection & Overview") {
                HStack(spacing: 12) {
                    Button(action: {
                        if let prevMonth = Calendar.current.date(byAdding: .month, value: -1, to: vm.selectedReportMonthDate) {
                            vm.selectedReportMonthDate = prevMonth
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .buttonStyle(.plain)

                    Menu {
                        ForEach(stats.availableMonths(), id: \.self) { monthDate in
                            Button(action: {
                                vm.selectedReportMonthDate = monthDate
                            }) {
                                Text(formatMonthTitle(monthDate))
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(report.monthTitle)
                                .font(.system(size: 14, weight: .bold))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Button(action: {
                        if let nextMonth = Calendar.current.date(byAdding: .month, value: 1, to: vm.selectedReportMonthDate) {
                            vm.selectedReportMonthDate = nextMonth
                        }
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button("This Month") {
                        vm.selectedReportMonthDate = Date()
                    }
                    .font(.system(size: 11, weight: .medium))
                    .buttonStyle(.link)
                }
            }

            // Monthly Highlights Card
            settingsCard(title: "\(report.monthTitle) Performance") {
                HStack(spacing: 24) {
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.15), lineWidth: 7)
                            .frame(width: 86, height: 86)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageEyeScore) / 100.0)
                            .stroke(Color(red: 0.60, green: 0.35, blue: 0.90), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .frame(width: 86, height: 86)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 4.5)
                            .frame(width: 68, height: 68)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageBreakComplianceRatio))
                            .stroke(Color(red: 0.98, green: 0.72, blue: 0.20), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                            .frame(width: 68, height: 68)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(Color.secondary.opacity(0.10), lineWidth: 3.5)
                            .frame(width: 52, height: 52)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageWellnessRatio))
                            .stroke(Color(red: 0.10, green: 0.85, blue: 0.80), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 52, height: 52)
                            .rotationEffect(.degrees(-90))

                        Text("\(report.averageEyeScore)%")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: report.overallIndexLevel.iconName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(report.overallIndexLevel.accentColor)

                            Text(report.overallIndexLevel.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(report.overallIndexLevel.accentColor)
                        }

                        Text("Monthly report for \(report.monthTitle). Tracked across \(report.activeDaysCount) active day\(report.activeDaysCount == 1 ? "" : "s") out of \(report.daysInMonth) days.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)

                        HStack(spacing: 12) {
                            Label("\(report.formattedTotalWorkTime) Total Screen Time", systemImage: "clock.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                            Label("\(report.totalBreaksCompleted) Breaks Taken", systemImage: "cup.and.saucer.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.teal)
                        }
                    }
                }
            }

            // Calendar Day-by-Day Activity Grid Card
            settingsCard(title: "Daily Breakdown for \(report.monthTitle)") {
                monthlyCalendarGridView(report: report)
            }

            // Monthly Activity & Penalty Ledger Card
            settingsCard(title: "Monthly Totals & Compliance Ledger") {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Text("Total Monthly Screen Time:").foregroundColor(.secondary)
                        Text(report.formattedTotalWorkTime).bold()
                        Text("Avg: \(report.formattedAvgDailyWorkTime)").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Total Breaks Completed:").foregroundColor(.secondary)
                        Text("\(report.totalBreaksCompleted)").bold()
                        Text("+\(report.totalBreaksCompleted * 3) pts recovery credits").font(.system(size: 11)).foregroundColor(.teal)
                    }
                    GridRow {
                        Text("Total Breaks Snoozed:").foregroundColor(.secondary)
                        Text("\(report.totalBreaksSnoozed)").bold()
                        Text("\(report.totalBreaksSnoozed) total snooze delays").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Total Skips (Prompt + Advance):").foregroundColor(.secondary)
                        Text("\(report.totalBreaksSkipped + report.totalAdvanceSkips)").bold()
                        Text("\(report.totalBreaksSkipped) prompt skips, \(report.totalAdvanceSkips) advance skips").font(.system(size: 11)).foregroundColor(report.totalBreaksSkipped + report.totalAdvanceSkips > 0 ? .orange : .secondary)
                    }
                    GridRow {
                        Text("Total Wellness Micro-habits:").foregroundColor(.secondary)
                        Text("\(report.totalWellnessCompleted)").bold()
                        Text("+\(report.totalWellnessCompleted) pts micro-habit wellness credits").font(.system(size: 11)).foregroundColor(.teal)
                    }
                    GridRow {
                        Text("Average Break Compliance:").foregroundColor(.secondary)
                        Text("\(Int((report.averageBreakComplianceRatio * 100).rounded()))%").bold()
                        Text("\(report.activeDaysCount) of \(report.daysInMonth) days active").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                }

                Divider().padding(.vertical, 4)

                HStack {
                    Text("Monthly Average Screen Score:")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Text("\(report.averageEyeScore)% (\(report.overallIndexLevel.title))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(report.overallIndexLevel.accentColor)
                }
            }

            // Diagnostics Card with "Generate Sample Month Data" and "Reset All"
            settingsCard(title: "Monthly Testing & Diagnostics") {
                VStack(spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Generate Sample Month History")
                                .font(.system(size: 13, weight: .medium))
                            Text("Populates past days in the month with realistic sample break history for reporting.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            stats.seedSampleMonthDataForTesting()
                        }) {
                            Text("Generate Sample Data")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset All Scores & History")
                                .font(.system(size: 13, weight: .medium))
                            Text("Permanently erases all historical daily stats, monthly reports, and all-time scores.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            stats.resetAllStats()
                        }) {
                            Text("Reset All")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.red)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Monthly Calendar Grid View
    private func monthlyCalendarGridView(report: MonthStatsReport) -> some View {
        let calendar = Calendar.current
        var comps = DateComponents()
        comps.year = report.year
        comps.month = report.month
        comps.day = 1
        let firstDate = calendar.date(from: comps) ?? Date()
        let firstWeekday = calendar.component(.weekday, from: firstDate) // 1 = Sunday, 7 = Saturday
        let leadingSpaces = max(0, firstWeekday - 1)

        let weekdaySymbols = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let todayComps = calendar.dateComponents([.year, .month, .day], from: Date())

        return VStack(spacing: 8) {
            // Weekday Header Row
            HStack {
                ForEach(weekdaySymbols, id: \.self) { sym in
                    Text(sym)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)

            LazyVGrid(columns: columns, spacing: 6) {
                // Empty leading cells before the 1st of the month
                ForEach(0..<leadingSpaces, id: \.self) { _ in
                    Color.clear
                        .frame(height: 44)
                }

                // Days 1 through daysInMonth
                ForEach(1...report.daysInMonth, id: \.self) { day in
                    let isToday = (todayComps.year == report.year && todayComps.month == report.month && todayComps.day == day)
                    let dayStat: DailyStats = (day - 1 < report.dailyStats.count) ? report.dailyStats[day - 1] : DailyStats(dateString: String(format: "%04d-%02d-%02d", report.year, report.month, day))
                    let isActive = (dayStat.workTimeSeconds > 0 || dayStat.totalBreaksScheduled > 0)

                    VStack(spacing: 2) {
                        Text("\(day)")
                            .font(.system(size: 11, weight: isToday ? .bold : (isActive ? .semibold : .regular)))
                            .foregroundColor(isToday ? .accentColor : (isActive ? .primary : .secondary.opacity(0.55)))

                        if isActive && dayStat.hasEnoughScreenTime {
                            Text("\(dayStat.eyeScore)%")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundColor(dayStat.indexLevel.accentColor)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule()
                                        .fill(dayStat.indexLevel.accentColor.opacity(0.18))
                                )
                        } else if isActive {
                            Text("\(dayStat.breaksCompleted) brk")
                                .font(.system(size: 8.5, weight: .medium, design: .rounded))
                                .foregroundColor(.secondary)
                        } else {
                            Circle()
                                .fill(Color.secondary.opacity(0.15))
                                .frame(width: 4, height: 4)
                                .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondary.opacity(isActive ? 0.08 : 0.03))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isToday ? Color.accentColor.opacity(0.8) : Color.clear, lineWidth: 1.2)
                    )
                    .contextMenu {
                        if isActive {
                            Button("Reset Score for \(dayStat.dateString)") {
                                stats.resetSpecificDayScore(dateString: dayStat.dateString)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Popover Gauge Space Layout Card
    private var statsGaugeSpaceLayoutCard: some View {
        settingsCard(icon: "rectangle.3.group", title: "Popover Gauge Space Layout") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Select what information flanks the circular rainbow gauge in the menu bar popover to make full use of card space:")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(StatsFlankStyle.allCases) { style in
                        let isSelected = settings.statsFlankStyle == style
                        let isCompanionDisabled = (style == .companion && !settings.companionEnabled)
                        Button(action: {
                            HapticFeedbackService.shared.buttonTap()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                                settings.statsFlankStyle = style
                            }
                        }) {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: style.icon)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(isSelected ? Color.accentColor : .secondary)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(style.title)
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundColor(.primary)
                                        if isCompanionDisabled {
                                            Text("Off")
                                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                                .foregroundColor(.secondary)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                                        } else if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(.accentColor)
                                        }
                                    }

                                    Text(isCompanionDisabled ? "Companion disabled" : style.subtitle)
                                        .font(.system(size: 9.5))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(9)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.65) : Color.secondary.opacity(0.18), lineWidth: isSelected ? 1.5 : 0.8)
                            )
                            .opacity(isCompanionDisabled ? 0.50 : 1.0)
                        }
                        .buttonStyle(.plain)
                        .disabled(isCompanionDisabled)
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundColor(.accentColor)
                    Text(settings.statsFlankStyle.description)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Reusable Score Calculation Rules Card
    private var scoreCalculationRulesCard: some View {
        settingsCard(title: "Score Calculation & Penalty Rules") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Screen Score starts with a 100-point benchmark. Penalties are deducted for missed breaks, repetitive snoozing, and prolonged screen strain. Recovery bonuses reward discipline and micro-habits.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineSpacing(2)

                Divider().padding(.vertical, 2)

                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                    GridRow {
                        Text("Break Prompt Skip").font(.system(size: 12, weight: .medium))
                        Text("-5 pts per skip").font(.system(size: 12)).foregroundColor(.orange)
                        Text("Skipping when the break screen is active").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Advance Skip").font(.system(size: 12, weight: .medium))
                        Text("-4 pts per skip").font(.system(size: 12)).foregroundColor(.orange)
                        Text("Skipping upcoming break before it starts").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Repeated Snooze").font(.system(size: 12, weight: .medium))
                        Text("-2 pts per snooze").font(.system(size: 12)).foregroundColor(.orange)
                        Text("First daily snooze is free; subsequent snoozes penalized").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Continuous Screen Strain").font(.system(size: 12, weight: .medium))
                        Text("-2 pts per 15 min").font(.system(size: 12)).foregroundColor(.orange)
                        Text("Working continuously past 45m without resting").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Break Completed").font(.system(size: 12, weight: .medium))
                        Text("+3 pts bonus").font(.system(size: 12)).foregroundColor(.teal)
                        Text("Successfully completing scheduled short or long break").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    GridRow {
                        Text("Wellness Habit").font(.system(size: 12, weight: .medium))
                        Text("+1 pt bonus").font(.system(size: 12)).foregroundColor(.teal)
                        Text("Completing water, posture, or blink reminders").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                }

                Divider().padding(.vertical, 2)

                HStack(spacing: 16) {
                    HStack(spacing: 4) {
                        Circle().fill(Color(red: 0.10, green: 0.85, blue: 0.80)).frame(width: 6, height: 6)
                        Text("Optimal: 90–100%").font(.system(size: 11, design: .rounded)).foregroundColor(.secondary)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(Color(red: 0.30, green: 0.70, blue: 0.98)).frame(width: 6, height: 6)
                        Text("Balanced: 75–89%").font(.system(size: 11, design: .rounded)).foregroundColor(.secondary)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(Color(red: 0.98, green: 0.72, blue: 0.20)).frame(width: 6, height: 6)
                        Text("Moderate: 60–74%").font(.system(size: 11, design: .rounded)).foregroundColor(.secondary)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(Color(red: 0.98, green: 0.35, blue: 0.35)).frame(width: 6, height: 6)
                        Text("High Strain: 0–59%").font(.system(size: 11, design: .rounded)).foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    private func formatMonthTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: date)
    }

    // MARK: - 8. General Detail
    private var generalDetail: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 20) {
                Text("General Settings")
                    .font(.title3.bold())

                settingsCard(title: "Iris Experience & Visual Style") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("", selection: $settings.uiStyle) {
                            ForEach(IrisUIStyle.allCases) { style in
                                Text(style.title).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Text(settings.uiStyle.description)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)

                        Divider().opacity(0.35)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text("Eye-Ergonomic Color Theme")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                Text("OPTION A DEFAULT")
                                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                                    .foregroundColor(PlayfulColor.primary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(PlayfulColor.primary.opacity(0.15)))
                            }

                            HStack(spacing: 8) {
                                ForEach(IrisColorTheme.allCases) { theme in
                                    let isSelected = settings.colorTheme == theme
                                    Button(action: {
                                        HapticFeedbackService.shared.buttonTap()
                                        AudioPlayerService.shared.playTactilePop()
                                        settings.colorTheme = theme
                                    }) {
                                        VStack(alignment: .leading, spacing: 5) {
                                            HStack(spacing: 5) {
                                                Circle()
                                                    .fill(theme.palette.primary)
                                                    .frame(width: 14, height: 14)
                                                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1))
                                                Circle()
                                                    .fill(theme.palette.secondary)
                                                    .frame(width: 14, height: 14)
                                                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1))
                                                Spacer()
                                                if isSelected {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .font(.system(size: 12))
                                                        .foregroundColor(theme.palette.primary)
                                                }
                                            }
                                            Text(theme.shortTitle)
                                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                                .foregroundColor(.primary)
                                                .lineLimit(1)
                                        }
                                        .padding(10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(isSelected ? theme.palette.primary.opacity(0.14) : Color(nsColor: .controlBackgroundColor).opacity(0.55))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .stroke(isSelected ? theme.palette.primary : Color.white.opacity(0.12), lineWidth: isSelected ? 1.8 : 1.0)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text(settings.colorTheme.description)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }

                        if settings.isPlayful {
                            HStack(spacing: 12) {
                                Button("Press Me! (3D Tap)") {
                                    // Live interactive haptic test
                                    HapticFeedbackService.shared.buttonTap()
                                }
                                .pressable3D(variant: .primary, cornerRadius: 12, depth: 3)

                                Button("Secondary Bevel") {
                                    // Live interactive haptic test
                                    HapticFeedbackService.shared.buttonTap()
                                }
                                .pressable3D(variant: .secondary, cornerRadius: 12, depth: 3)

                                Spacer()
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                // Companion Switch & Mascot Character Sanctuary Card (applies app-wide)
                settingsCard(icon: "sparkles", title: "Companion (Mascots & Sanctuary)") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Companion Mode")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                Text(settings.companionEnabled
                                     ? "Show mascots, sanctuary perks, and companion voice across popups, Dynamic Island, timer, breaks, and celebrations"
                                     : "Off app-wide — clean native icons replace mascots across popups, Dynamic Island, popover, breaks, and celebrations")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer(minLength: 8)

                            Toggle("Companion", isOn: $settings.companionEnabled)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .accessibilityLabel("Enable Companion app-wide")
                        }
                        .onChange(of: settings.companionEnabled) { enabled in
                            if !enabled {
                                vm.benchPetReaction = nil
                                vm.isBenchPetCelebrating = false
                            }
                        }

                        if settings.companionEnabled {
                            Divider().opacity(0.35)

                            Text("Choose your everyday eye-care companion from nature. Try all 5 and switch between them at any time:")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)

                            // 5 Interactive Character Preview Cards - Fitted side-by-side without overflow
                            HStack(spacing: 8) {
                                ForEach(MascotCharacter.allCases) { character in
                                    mascotChoiceCard(character: character)
                                }
                            }
                            .padding(.vertical, 4)

                            // Selected Character Sanctuary & Live Testing Bench
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .center, spacing: 14) {
                                    CompanionSanctuaryHabitatView(
                                        lifetimeActions: stats.lifetimeRestActionsCount,
                                        mood: vm.isBenchPetCelebrating ? .celebrating : vm.testMascotMood,
                                        actionKind: vm.isBenchPetCelebrating ? nil : vm.testEmoteKind,
                                        mascotSize: 60
                                    ) {
                                        vm.triggerBenchPet(
                                            character: settings.activeMascot,
                                            eyeScore: stats.todayStats.eyeScore,
                                            streakDays: stats.currentStreakDays
                                        )
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(settings.activeMascot.title)
                                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                            Text("ACTIVE")
                                                .font(.system(size: 9, weight: .black, design: .rounded))
                                                .foregroundColor(PlayfulColor.mintGreen)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(PlayfulColor.mintGreen.opacity(0.18)))

                                            Button(action: {
                                                HapticFeedbackService.shared.buttonTap()
                                                vm.showingRankChart.toggle()
                                            }) {
                                                HStack(spacing: 3) {
                                                    Image(systemName: stats.currentIdentityRank.badgeIcon)
                                                        .font(.system(size: 8.5, weight: .bold))
                                                    Text(stats.currentIdentityRank.rawValue)
                                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                                }
                                                .foregroundColor(PlayfulColor.secondary)
                                                .padding(.horizontal, 6.5)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(PlayfulColor.secondary.opacity(0.16)))
                                            }
                                            .buttonStyle(.plain)
                                            .help("Click to view full Identity Rank chart")
                                            .popover(isPresented: $vm.showingRankChart, arrowEdge: .bottom) {
                                                IdentityRankChartView(
                                                    lifetimeActions: stats.lifetimeRestActionsCount,
                                                    compact: false
                                                ) {
                                                    vm.showingRankChart = false
                                                }
                                                .frame(width: 310)
                                                .padding(8)
                                            }
                                        }

                                        if let petQuip = vm.benchPetReaction {
                                            Text("💬 \"\(petQuip)\"")
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .foregroundColor(PlayfulColor.secondary)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(PlayfulColor.secondary.opacity(0.14)))
                                        } else if let activeKind = vm.testEmoteKind {
                                            let acc = MascotActionAccessory.forAction(kind: activeKind, character: settings.activeMascot)
                                            HStack(spacing: 5) {
                                                Text(acc.emoji)
                                                    .font(.system(size: 10))
                                                Text("Emote: \(acc.emoteTitle) · Tap mascot to pet!")
                                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                                    .foregroundColor(acc.accentFill)
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(Capsule().fill(acc.accentFill.opacity(0.14)))
                                        }

                                        Text(settings.activeMascot.description)
                                            .font(.system(size: 11.5))
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)

                                        // Interactive Expression Tester
                                        HStack(spacing: 8) {
                                            Text("Test mood:")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(.secondary)

                                            moodFilterPill(title: "Idle", mood: .idle)
                                            moodFilterPill(title: "Break", mood: .encouraging)
                                            moodFilterPill(title: "Celebrate", mood: .celebrating)
                                            moodFilterPill(title: "Sleepy", mood: .sleepy)
                                        }
                                        .padding(.top, 4)
                                    }
                                }

                                // Sanctuary Collection Progress Strip (White-Hat Permanent Props)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text("Companion Sanctuary Props (\(stats.unlockedSanctuaryProps.count)/\(SanctuaryProp.allCases.count) Unlocked)")
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        Text("\(stats.lifetimeRestActionsCount) total rests completed")
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .foregroundColor(PlayfulColor.primary)
                                    }

                                    HStack(spacing: 6) {
                                        ForEach(SanctuaryProp.allCases) { prop in
                                            let unlocked = prop.isUnlocked(lifetimeActions: stats.lifetimeRestActionsCount)
                                            VStack(spacing: 3) {
                                                Image(systemName: unlocked ? prop.symbolName : "lock.fill")
                                                    .font(.system(size: 11.5, weight: .bold))
                                                    .foregroundColor(unlocked ? prop.tintColor : .secondary.opacity(0.6))
                                                Text(unlocked ? prop.title : "\(prop.unlockThreshold) rests")
                                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                                    .foregroundColor(unlocked ? .primary : .secondary.opacity(0.65))
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.85)
                                            }
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 6)
                                            .frame(maxWidth: .infinity)
                                            .background(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .fill(unlocked ? prop.tintColor.opacity(0.14) : Color(nsColor: .controlBackgroundColor).opacity(0.45))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .stroke(unlocked ? prop.tintColor.opacity(0.42) : Color.white.opacity(0.08), lineWidth: 1)
                                            )
                                        }
                                    }
                                }

                                Divider().opacity(0.35)

                                // Interactive All 5 Unique Popups & Emotes Showcase
                                let waterAcc = MascotActionAccessory.forAction(kind: "water", character: settings.activeMascot)
                                let postureAcc = MascotActionAccessory.forAction(kind: "posture", character: settings.activeMascot)
                                let blinkAcc = MascotActionAccessory.forAction(kind: "blink", character: settings.activeMascot)
                                let stretchAcc = MascotActionAccessory.forAction(kind: "stretch", character: settings.activeMascot)
                                let breathAcc = MascotActionAccessory.forAction(kind: "breath", character: settings.activeMascot)

                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(alignment: .center, spacing: 8) {
                                        Image(systemName: "bell.badge.fill")
                                            .font(.system(size: 12))
                                            .foregroundColor(PlayfulColor.sunflower)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("All 5 Popups & Unique Emotes")
                                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                                .foregroundColor(.primary)
                                                .lineLimit(1)

                                            Text("Tap card to preview, or swipe popup right to dismiss.")
                                                .font(.system(size: 10.5))
                                                .foregroundColor(.secondary)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Button(action: {
                                            wellness.triggerAllRemindersPreview(character: settings.activeMascot)
                                        }) {
                                            HStack(spacing: 5) {
                                                Image(systemName: "play.fill")
                                                    .font(.system(size: 9))
                                                Text("Preview All on Screen")
                                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                            }
                                        }
                                        .pressable3D(variant: .primary, cornerRadius: 10, depth: 2)
                                    }

                                    // Unified Interactive 5-Popup Gallery Row
                                    HStack(spacing: 6) {
                                        let items: [(kind: String, title: String, acc: MascotActionAccessory)] = [
                                            ("posture", "Posture", postureAcc),
                                            ("water", "Water", waterAcc),
                                            ("blink", "Blink", blinkAcc),
                                            ("stretch", "Stretch", stretchAcc),
                                            ("breath", "Breath", breathAcc)
                                        ]

                                        ForEach(items, id: \.kind) { item in
                                            let isEmoteSelected = vm.testEmoteKind == item.kind
                                            Button(action: {
                                                HapticFeedbackService.shared.buttonTap()
                                                vm.testEmoteKind = item.kind
                                                vm.testMascotMood = item.acc.mascotMood
                                            }) {
                                                VStack(spacing: 4) {
                                                    IrisMascotView(
                                                        size: 26,
                                                        mood: item.acc.mascotMood,
                                                        character: settings.activeMascot,
                                                        actionKind: item.kind
                                                    )
                                                    .frame(width: 34, height: 34)

                                                    Text(item.title)
                                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                                        .foregroundColor(.primary)

                                                    Text(item.acc.emoteTitle)
                                                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                                                        .foregroundColor(item.acc.accentFill)
                                                        .lineLimit(2)
                                                        .multilineTextAlignment(.center)
                                                        .fixedSize(horizontal: false, vertical: true)
                                                }
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 8)
                                                .frame(maxWidth: .infinity, minHeight: 82)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .fill(isEmoteSelected ? item.acc.accentFill.opacity(0.14) : Color(nsColor: .controlBackgroundColor).opacity(0.6))
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .stroke(item.acc.accentFill.opacity(isEmoteSelected ? 0.9 : 0.35), lineWidth: isEmoteSelected ? 2.0 : 1.0)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.7))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                        }
                    }
                }

                settingsCard(title: "Habit Psychology, Rest Shields & Microcopy") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(PlayfulColor.skyBlue.opacity(0.18))
                                    .frame(width: 24, height: 24)
                                Image(systemName: "shield.lefthalf.filled")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(PlayfulColor.skyBlue)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Rest Shields (Streak Protection): \(stats.restShieldsCount) / \(stats.maxRestShields)")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("Automatically protects your streak on busy crunch days; earn +1 every 5 completed days")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }

                        Divider().opacity(0.35)

                        Toggle(isOn: $settings.isCrunchPauseEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Crunch / Weekend Pause Mode")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Preserve your streak cleanly on scheduled off-days or heavy sprint weekends")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        Divider().opacity(0.35)

                        Toggle(isOn: $settings.contextualCopyEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Witty contextual microcopy")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Rotate time-of-day, streak, and companion-voiced lines to avoid alert fatigue")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        Divider().opacity(0.35)

                        Toggle(isOn: $settings.tactileSoundDelightsEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Tactile micro-delight chimes")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Soft confirmation sounds on tiny wins, theme taps, and companion interactions")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }

                settingsCard(title: "Menu Bar & Startup") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $settings.notchWhisperEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Enable Notch Whisper")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Show a subtle dark capsule whisper under your Mac's notch ahead of breaks")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        Divider().opacity(0.35)

                        Toggle(isOn: Binding(
                            get: { !settings.showMenuBarTimer },
                            set: { settings.showMenuBarTimer = !$0 }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hide timer next to menu bar icon")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Show only the Iris icon in your macOS menu bar (hover icon to peek at remaining time)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        Divider().opacity(0.35)

                        Toggle(isOn: Binding(
                            get: { launchManager.isEnabled },
                            set: { launchManager.setStartAtLogin($0) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Start Iris at login")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Automatically launch Iris when you log in to your Mac")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        if !launchManager.statusMessage.isEmpty {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.teal)
                                Text(launchManager.statusMessage)
                                    .font(.system(size: 11, design: .rounded))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.top, 2)
                        }

                        Toggle(isOn: $settings.autoStartOnLaunch) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Automatically start counter on launch")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Immediately begin 20-minute countdown to next Look Away break")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }

                settingsCard(title: "Discipline Mode") {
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
                }

                settingsCard(title: "Snooze Limits") {
                    HStack {
                        Text("Max snoozes allowed per day")
                        Spacer()
                        HStack(spacing: 8) {
                            Text("\(settings.dailySnoozeLimit)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Stepper("", value: $settings.dailySnoozeLimit, in: 0...20)
                                .labelsHidden()
                        }
                    }

                    HStack {
                        Text("Snoozes used today")
                        Spacer()
                        Text("\(stats.snoozesUsedToday) / \(settings.dailySnoozeLimit)")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    // MARK: - Shared Notch Whisper Settings Card
    private var notchWhisperSettingsCard: some View {
        settingsCard(title: "Notch Whisper") {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(red: 0.12, green: 0.13, blue: 0.16))
                        .frame(width: 22, height: 22)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(PlayfulColor.mintGreen.opacity(0.6), lineWidth: 1)
                        )
                    Image(systemName: "macwindow.on.rectangle")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(PlayfulColor.mintGreen)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Enable Notch Whisper")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.primary)
                    Text("Whisper upcoming break countdowns out of the top center notch area")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Toggle("", isOn: $settings.notchWhisperEnabled)
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                settings.notchWhisperEnabled.toggle()
            }

            if settings.notchWhisperEnabled {
                Divider().padding(.vertical, 2)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Whisper lead time")
                            .font(.system(size: 13))
                        Text("When the notch whisper peeks out before a break begins")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Picker("", selection: $settings.notchWhisperLeadTime) {
                        Text("5 seconds before").tag(5)
                        Text("10 seconds before").tag(10)
                        Text("15 seconds before (Default)").tag(15)
                        Text("20 seconds before").tag(20)
                        Text("30 seconds before").tag(30)
                    }
                    .labelsHidden()
                    .frame(width: 195)
                }

                Divider().padding(.vertical, 2)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Preview Notch Whisper")
                            .font(.system(size: 13))
                        Text("Hover over the notch capsule to expand Rest Now & Snooze controls")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        if notchController.isPreviewing {
                            notchController.cancelPreview()
                        } else {
                            notchController.previewWhisper(duration: 10.0)
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: notchController.isPreviewing ? "stop.fill" : "play.fill")
                            Text(notchController.isPreviewing ? "Hide Preview" : "Preview Whisper")
                        }
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(notchController.isPreviewing ? .red : .teal)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(notchController.isPreviewing ? Color.red.opacity(0.12) : Color.teal.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 9. About Detail
    private var aboutDetail: some View {
        let isDark = colorScheme == .dark
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.1.1"
        return VStack(spacing: 18) {
            Spacer(minLength: 10)

            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [PlayfulColor.primary.opacity(0.28), Color.clear],
                                center: .center,
                                startRadius: 6,
                                endRadius: 56
                            )
                        )
                        .frame(width: 104, height: 104)

                    if let appIcon = NSImage(named: NSImage.applicationIconName) {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 5)
                    } else {
                        Image(systemName: "eye.circle.fill")
                            .font(.system(size: 58))
                            .foregroundColor(PlayfulColor.primary)
                    }
                }

                Text("Iris")
                    .font(.system(size: 26, weight: .bold, design: .rounded))

                Text("Version \(appVersion) (Biophilic Sage Edition)")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)

                Text("Crafted for healthy screen habits and mindful eye wellness.")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }

            BuyMeACoffeeButton(style: .heroCard)
                .padding(.horizontal, 20)

            HStack(spacing: 10) {
                aboutCommunityLink(title: "Website", icon: "safari.fill") {
                    IrisSupportLinks.openWebsite()
                }
                aboutCommunityLink(title: "GitHub", icon: "chevron.left.forwardslash.chevron.right") {
                    IrisSupportLinks.openGitHub()
                }
                aboutCommunityLink(title: "Discussions", icon: "bubble.left.and.bubble.right.fill") {
                    MenuBarManager.shared.openDiscord()
                }
            }
            .foregroundColor(isDark ? .white.opacity(0.85) : .primary.opacity(0.8))

            Spacer(minLength: 10)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    private func aboutCommunityLink(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayfulRadius.icon, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
        .satisfyingPopOnHover()
    }

    private func mascotChoiceCard(character: MascotCharacter) -> some View {
        let isSelected = settings.activeMascot == character

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            settings.activeMascot = character
            // Selecting any mascot character automatically presents all 5 popups together on screen
            wellness.triggerAllRemindersPreview(character: character)
        }) {
            VStack(spacing: 5) {
                IrisMascotView(size: 38, mood: .encouraging, character: character)
                    .frame(width: 44, height: 44)

                Text(character.name)
                    .font(.system(size: 11, weight: isSelected ? .heavy : .semibold, design: .rounded))
                    .foregroundColor(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if isSelected {
                    Text("Active")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(PlayfulColor.mintGreen)
                } else {
                    Text("Select")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary.opacity(0.6))
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? PlayfulColor.mintGreen.opacity(0.12) : Color(nsColor: .controlBackgroundColor).opacity(0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? PlayfulColor.mintGreen : Color.white.opacity(0.12), lineWidth: isSelected ? 2.0 : 1.0)
            )
        }
        .buttonStyle(.plain)
    }

    private func moodFilterPill(title: String, mood: MascotMood) -> some View {
        let isSelected = vm.testEmoteKind == nil && vm.testMascotMood == mood
        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            vm.testEmoteKind = nil
            vm.testMascotMood = mood
        }) {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                .foregroundColor(isSelected ? .white : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(isSelected ? PlayfulColor.mintGreen : Color(nsColor: .controlBackgroundColor).opacity(0.6))
                )
        }
        .buttonStyle(.plain)
    }
}
