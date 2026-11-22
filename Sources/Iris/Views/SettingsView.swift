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
            return Color(red: 0.95, green: 0.35, blue: 0.65)
        case .lockScreen, .sounds:
            return Color(red: 0.98, green: 0.55, blue: 0.25)
        case .about:
            return Color(red: 0.95, green: 0.80, blue: 0.20)
        }
    }
}

final class SettingsViewModel: ObservableObject {
    @Published var selectedSection: SettingsSidebarSection = .screenBreaks
    @Published var isAddingPlannedBreak: Bool = false
    @Published var newPlannedBreakName: String = "Gym"
    @Published var newPlannedBreakTime: String = "11:15"
    @Published var newPlannedBreakDuration: Int = 60
    @Published var newPlannedBreakDays: [Int] = [1, 2, 3, 4, 5]
    @Published var newPlannedBreakIcon: String = "dumbbell.fill"
    @Published var showCustomizeBreakScreen: Bool = false
}

public struct SettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @ObservedObject var wellness = WellnessManager.shared
    @StateObject private var vm = SettingsViewModel()

    public init() {}

    public var body: some View {
        NavigationSplitView {
            sidebarView
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 250)
        } detail: {
            detailContent
                .frame(minWidth: 460, minHeight: 480)
        }
        .frame(width: 760, height: 560)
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

    // MARK: - 1. Screen Breaks Detail (Matches Iris Screenshot 2)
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
                                get: { "custom" },
                                set: { _ in }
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

                            Text("Customize break screen")
                                .font(.system(size: 13))
                                .foregroundColor(.primary)

                            Spacer()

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

                        Text("Every 3rd break is a 5 mins long break")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                    }

                    Divider().padding(.vertical, 2)

                    // Office hours row
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 0.95, green: 0.35, blue: 0.65))
                                .frame(width: 22, height: 22)
                            Image(systemName: "briefcase.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        Text("Office hours")
                            .font(.system(size: 13))

                        Spacer()

                        Text("08:00 to 02:00 everyday")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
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

                    Toggle("Lock my Mac automatically when a break starts", isOn: $settings.lockMacOnBreakStart)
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

                Text("Customize Break Screen")
                    .font(.title3.bold())

                // Appearance & Break Style
                settingsCard(title: "Appearance") {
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

                // Tactile Textures Selector (Iris 2.5)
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
            }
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

    // MARK: - 2. Planned Breaks Detail (Screenshot 4 & 5)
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

                                Text("\(pb.timeString) for \(pb.durationMinutes) mins • \(pb.repeatDays.count == 7 ? "Every day" : "\(pb.repeatDays.count) days/week")")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Button(action: {
                                if let idx = settings.plannedBreaks.firstIndex(where: { $0.id == pb.id }) {
                                    settings.plannedBreaks.remove(at: idx)
                                }
                            }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                        Divider()
                    }

                    Button("+ Add Planned Break") {
                        vm.isAddingPlannedBreak.toggle()
                    }
                    .padding(.top, 4)
                }

                if vm.isAddingPlannedBreak {
                    settingsCard(title: "New Planned Break") {
                        TextField("Name (e.g. Lunch Break, Gym)", text: $vm.newPlannedBreakName)
                            .textFieldStyle(.roundedBorder)

                        HStack {
                            Text("Starts at:")
                                .font(.system(size: 13))
                            TextField("13:00", text: $vm.newPlannedBreakTime)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80)

                            Spacer()

                            Text("Duration:")
                                .font(.system(size: 13))
                            Picker("", selection: $vm.newPlannedBreakDuration) {
                                Text("15 min").tag(15)
                                Text("30 min").tag(30)
                                Text("45 min").tag(45)
                                Text("1 hour").tag(60)
                            }
                            .labelsHidden()
                            .frame(width: 100)
                        }

                        HStack(spacing: 8) {
                            Spacer()
                            Button("Cancel") {
                                vm.isAddingPlannedBreak = false
                            }
                            Button("Save Break") {
                                let trimmed = vm.newPlannedBreakTime.trimmingCharacters(in: .whitespacesAndNewlines)
                                let regex = try? NSRegularExpression(pattern: "^([01]?[0-9]|2[0-3]):[0-5][0-9]$")
                                let isValid = regex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: trimmed.utf16.count)) != nil
                                let formattedTime = isValid ? (trimmed.count == 4 ? "0" + trimmed : trimmed) : "13:00"
                                
                                let newPB = PlannedBreak(
                                    name: vm.newPlannedBreakName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Planned Break" : vm.newPlannedBreakName,
                                    timeString: formattedTime,
                                    durationMinutes: max(1, vm.newPlannedBreakDuration),
                                    repeatDays: [1, 2, 3, 4, 5, 6, 7],
                                    icon: "cup.and.saucer.fill"
                                )
                                settings.plannedBreaks.append(newPB)
                                vm.isAddingPlannedBreak = false
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
            }
            .padding(24)
        }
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

                // Animation Style Selector (Pill, Glass Orb, Hold-to-Complete, Combined Stack)
                settingsCard(title: "Reminder Animation Style") {
                    HStack(spacing: 10) {
                        animationStyleCard(id: "pill", title: "Liquid Glass Pill", icon: "capsule.fill")
                        animationStyleCard(id: "orb", title: "Glowing Glass Orb", icon: "circle.circle.fill")
                        animationStyleCard(id: "held", title: "Hold to Complete", icon: "hand.tap.fill")
                        animationStyleCard(id: "combined", title: "Combined Stack", icon: "square.stack.3d.up.fill")
                    }

                    HStack {
                        Text("Active: \(settings.reminderAnimation.capitalized)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.teal)
                        Spacer()
                        Button("▶ Preview Selected Animation") {
                            wellness.triggerWaterReminder()
                        }
                    }
                    .padding(.top, 6)
                }

                // Lottie, Rive & Pow Satisfying Animation Studio
                settingsCard(title: "Satisfying Animation Engine (Lottie, Rive & Pow)") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Hardware-accelerated vector and physics animations active across reminders:")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        HStack(spacing: 16) {
                            // Lottie Blink Preview
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerBlinkReminder()
                                }) {
                                    LottieView(name: "blink", speed: 1.2)
                                        .frame(width: 54, height: 54)
                                        .background(Circle().fill(Color.cyan.opacity(0.12)))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Lottie Blink")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Lottie Water Ripple
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerWaterReminder()
                                }) {
                                    LottieView(name: "water", speed: 1.0)
                                        .frame(width: 54, height: 54)
                                        .background(Circle().fill(Color.blue.opacity(0.12)))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Lottie Water")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Pow Burst Interactive Button
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerWaterReminder()
                                }) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.teal)
                                        .frame(width: 54, height: 54)
                                        .background(Circle().fill(Color.teal.opacity(0.15)))
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Pow Sparkles")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Rive Squash & Stretch Button
                            VStack(spacing: 6) {
                                Button(action: {
                                    wellness.triggerStretchReminder()
                                }) {
                                    Image(systemName: "figure.stand")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.orange)
                                        .frame(width: 54, height: 54)
                                        .background(Circle().fill(Color.orange.opacity(0.15)))
                                }
                                .buttonStyle(.plain)
                                .satisfyingPopOnHover()

                                Text("Rive Physics")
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
                    }
                }
            }
            .padding(24)
        }
        .onChange(of: settings.waterReminderEnabled) { _ in wellness.restartTimers() }
        .onChange(of: settings.waterReminderInterval) { _ in wellness.restartTimers() }
        .onChange(of: settings.postureReminderEnabled) { _ in wellness.restartTimers() }
        .onChange(of: settings.postureReminderInterval) { _ in wellness.restartTimers() }
        .onChange(of: settings.blinkReminderEnabled) { _ in wellness.restartTimers() }
        .onChange(of: settings.blinkReminderInterval) { _ in wellness.restartTimers() }
    }

    private func animationStyleCard(id: String, title: String, icon: String) -> some View {
        let isSelected = settings.reminderAnimation.lowercased() == id.lowercased()

        return Button(action: {
            settings.reminderAnimation = id
        }) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(isSelected ? Color(red: 0.95, green: 0.35, blue: 0.65) : .secondary)

                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .primary : .secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(isSelected ? 0.9 : 0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color(red: 0.95, green: 0.35, blue: 0.65) : Color.white.opacity(0.15), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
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

                    Button("▶ Test Lock Screen Pill Now") {
                        LockScreenWidgetController.shared.presentWidget()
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
            }
            .padding(24)
        }
    }

    // MARK: - 6. Sounds Detail
    private var soundsDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Audio Effects & Chimes")
                    .font(.title3.bold())

                settingsCard(title: "Chime Settings") {
                    Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)

                    if settings.soundEnabled {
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
                            Button("▶ Start") { AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme) }
                            Button("▶ End") { AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme) }
                            Button("▶ Tick") { AudioPlayerService.shared.playTick() }
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - 7. Stats Detail
    private var statsDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Statistics & Eye Health")
                    .font(.title3.bold())

                settingsCard(title: "Today's Eye Health Score") {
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
                            Text("Calculated from short break adherence, snooze count, and active work stretches.")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                settingsCard(title: "Activity Summary") {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                        GridRow {
                            Text("Breaks Completed:").foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksCompleted)").bold()
                        }
                        GridRow {
                            Text("Breaks Snoozed:").foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksSnoozed)").bold()
                        }
                        GridRow {
                            Text("Breaks Skipped:").foregroundColor(.secondary)
                            Text("\(stats.todayStats.breaksSkipped)").bold()
                        }
                        GridRow {
                            Text("Total Screen Time:").foregroundColor(.secondary)
                            Text("\(Int(stats.todayStats.workTimeSeconds / 60)) minutes").bold()
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - 8. General Detail
    private var generalDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("General Settings")
                    .font(.title3.bold())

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
            .padding(24)
        }
    }

    // MARK: - 9. About Detail
    private var aboutDetail: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "eye.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.teal)

            Text("Iris")
                .font(.system(size: 26, weight: .bold, design: .rounded))

            Text("Version 2.5.0 (macOS Liquid Glass Edition)")
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            Text("Crafted for healthy screen habits and mindful eye wellness.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}
