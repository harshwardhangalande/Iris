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
            return IrisDesign.Settings.generalBadge
        case .lockScreen, .sounds:
            return IrisDesign.Settings.soundBadge
        case .about:
            return IrisDesign.Settings.aboutBadge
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
    @Published var showingRankChart: Bool = false
    @Published var showSettingsIrisKey: Bool = false
    @Published var isWindowOpen: Bool = false

    // MARK: - Search & Navigation State
    @Published var searchText: String = ""
    @Published var selectedSearchItemID: String? = nil
    @Published var pendingScrollRequest: SettingsSearchScrollRequest? = nil
    @Published var highlightedAnchorID: String? = nil
    @Published var focusSearchRequestToken: UUID = UUID()
    @Published var blurSearchRequestToken: UUID = UUID()
    var isSearchFieldFocused: Bool = false
    private var highlightClearWorkItem: DispatchWorkItem?
    private var keyMonitor: Any?

    deinit {
        removeSearchKeyMonitor()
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

        guard !editPlannedBreakDays.isEmpty,
              let formattedTime = PlannedBreak.normalizedTime(editPlannedBreakTime) else { return }

        var updated = settings.plannedBreaks[index]
        updated.name = editPlannedBreakName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Planned Break" : editPlannedBreakName
        updated.timeString = formattedTime
        updated.durationMinutes = max(1, editPlannedBreakDuration)
        updated.repeatDays = editPlannedBreakDays
        updated.icon = editPlannedBreakIcon

        settings.plannedBreaks[index] = updated
        editingPlannedBreakId = nil
    }

    func saveNewPlannedBreak(settings: AppSettings) {
        guard !newPlannedBreakDays.isEmpty,
              let formattedTime = PlannedBreak.normalizedTime(newPlannedBreakTime) else { return }

        let newPB = PlannedBreak(
            name: newPlannedBreakName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Planned Break" : newPlannedBreakName,
            timeString: formattedTime,
            durationMinutes: max(1, newPlannedBreakDuration),
            repeatDays: newPlannedBreakDays,
            icon: newPlannedBreakIcon
        )
        settings.plannedBreaks.append(newPB)
        isAddingPlannedBreak = false
    }

    func navigate(to item: SettingsSearchItem, settings: AppSettings = .shared) {
        navigate(to: item, availability: SettingsSearchAvailability.from(settings: settings))
    }

    func navigate(to item: SettingsSearchItem, availability: SettingsSearchAvailability) {
        var targetAnchor = item.target.resolvedAnchorID(using: availability)

        if let customize = item.target.customizeBreakScreen {
            showCustomizeBreakScreen = customize
        }

        if let subTab = item.target.statsSubTab {
            selectedStatsSubTab = subTab
        }

        if targetAnchor == "plannedBreaks.addBreak", isAddingPlannedBreak {
            targetAnchor = item.target.fallbackAnchorID ?? "plannedBreaks.scheduled"
        }

        selectedSection = item.target.section
        pendingScrollRequest = SettingsSearchScrollRequest(
            id: UUID(),
            section: item.target.section,
            anchorID: targetAnchor
        )
        scheduleHighlight(for: targetAnchor)
    }

    func requestSearchFocus() {
        focusSearchRequestToken = UUID()
    }

    func requestSearchBlur() {
        blurSearchRequestToken = UUID()
    }

    func clearSearch() {
        searchText = ""
        selectedSearchItemID = nil
    }

    private func matchingFlatItems(for query: String) -> [SettingsSearchItem] {
        guard !SettingsSearchIndex.queryTokens(for: query).isEmpty else { return [] }
        return SettingsSearchIndex.flattenedItems(
            from: SettingsSearchIndex.searchGroups(query: query)
        )
    }

    func syncSearchSelection(for query: String) {
        let flat = matchingFlatItems(for: query)
        guard !flat.isEmpty else {
            selectedSearchItemID = nil
            return
        }
        if let current = selectedSearchItemID, flat.contains(where: { $0.id == current }) {
            return
        }
        selectedSearchItemID = flat.first?.id
    }

    func moveSearchSelection(step: Int) {
        let flat = matchingFlatItems(for: searchText)
        guard !flat.isEmpty else { return }
        if let current = selectedSearchItemID,
           let idx = flat.firstIndex(where: { $0.id == current }) {
            let next = (idx + step + flat.count) % flat.count
            selectedSearchItemID = flat[next].id
        } else {
            selectedSearchItemID = step >= 0 ? flat.first?.id : flat.last?.id
        }
    }

    func activateSelectedOrTopSearchResult(settings: AppSettings = .shared) {
        let flat = matchingFlatItems(for: searchText)
        guard !flat.isEmpty else { return }
        let target = flat.first(where: { $0.id == selectedSearchItemID }) ?? flat[0]
        selectedSearchItemID = target.id
        navigate(to: target, settings: settings)
    }

    func installSearchKeyMonitorIfNeeded() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                  self.isWindowOpen,
                  NSApp.modalWindow == nil,
                  let window = event.window,
                  window === NSApp.keyWindow,
                  window.title == "Iris Settings" else {
                return event
            }

            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])

            if mods == .command, event.charactersIgnoringModifiers?.lowercased() == "f" {
                self.requestSearchFocus()
                return nil
            }

            if event.keyCode == 53, mods.isEmpty {
                if self.isSearchFieldFocused {
                    if !self.searchText.isEmpty {
                        self.clearSearch()
                    } else {
                        self.requestSearchBlur()
                    }
                    return nil
                } else if !self.searchText.isEmpty && !(window.firstResponder is NSTextView) {
                    self.clearSearch()
                    return nil
                }
                return event
            }

            let hasActiveIME = (window.firstResponder as? NSTextView)?.hasMarkedText() == true
            if (event.keyCode == 36 || event.keyCode == 76),
               mods.isEmpty,
               !hasActiveIME,
               self.isSearchFieldFocused {
                if !SettingsSearchIndex.queryTokens(for: self.searchText).isEmpty {
                    self.activateSelectedOrTopSearchResult()
                }
                return nil
            }

            if (event.keyCode == 125 || event.keyCode == 126),
               mods.isEmpty,
               !hasActiveIME,
               self.isSearchFieldFocused,
               !SettingsSearchIndex.queryTokens(for: self.searchText).isEmpty {
                self.moveSearchSelection(step: event.keyCode == 125 ? 1 : -1)
                return nil
            }

            return event
        }
    }

    func removeSearchKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    func clearHighlight() {
        highlightClearWorkItem?.cancel()
        highlightClearWorkItem = nil
        highlightedAnchorID = nil
    }

    func resetTransientSearchStateOnClose() {
        clearHighlight()
        pendingScrollRequest = nil
        searchText = ""
        selectedSearchItemID = nil
        isSearchFieldFocused = false
        removeSearchKeyMonitor()
    }

    private func scheduleHighlight(for anchorID: String) {
        highlightClearWorkItem?.cancel()
        highlightedAnchorID = anchorID
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.highlightedAnchorID == anchorID {
                self.highlightedAnchorID = nil
            }
        }
        highlightClearWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }
}

struct SettingsSearchScrollRequest: Equatable {
    let id: UUID
    let section: SettingsSidebarSection
    let anchorID: String
}

public struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    private typealias Layout = IrisDesign.Settings
    private typealias Space = IrisDesign.Space
    private typealias TypeStyle = IrisDesign.Typography
    private typealias Radius = IrisDesign.Radius

    private var appearance: IrisDesign.Appearance {
        .init(dark: colorScheme == .dark, theme: settings.colorTheme,
              increasedContrast: contrast == .increased,
              reduceTransparency: reduceTransparency, reduceMotion: reduceMotion)
    }

    @FocusState private var isSearchFieldFocused: Bool
    @ObservedObject var settings: AppSettings
    @ObservedObject var stats: StatsManager
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @ObservedObject var wellness = WellnessManager.shared
    @ObservedObject var parkedOrbs = ParkedOrbWindowController.shared
    @ObservedObject var launchManager = LaunchAtLoginManager.shared
    #if !IRIS_SANDBOX
    @ObservedObject var lockScreenWidget = LockScreenWidgetController.shared
    #endif
    @ObservedObject var glowController = ScreenEdgeGlowController.shared
    @ObservedObject var videoDetector = VideoPlaybackDetector.shared
    @ObservedObject var vm: SettingsViewModel

    public init() {
        self.init(settings: .shared, stats: .shared, vm: .shared)
    }

    init(settings: AppSettings, stats: StatsManager, vm: SettingsViewModel) {
        self.settings = settings
        self.stats = stats
        self.vm = vm
    }

    public var body: some View {
        HStack(spacing: Space.zero) {
            sidebarView
                .frame(width: Layout.sidebar)
                .modifier(IrisDesign.Glass(shape: RoundedRectangle(cornerRadius: Radius.large, style: .continuous),
                                           role: .panel, appearance: appearance))
                .background {
                    if !appearance.opaque {
                        RoundedRectangle(cornerRadius: Radius.large, style: .continuous)
                            .fill(appearance.sidebarLight)
                    }
                }
                .padding(.vertical, Space.small)
                .padding(.leading, Space.small)
            detailContent
                .frame(minWidth: Layout.detail, maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(appearance.settingsCanvas)
        .font(TypeStyle.body)
        .tint(appearance.settingsTint)
        .frame(minWidth: Layout.minimum.width, idealWidth: Layout.preferred.width,
               minHeight: Layout.minimum.height, idealHeight: Layout.preferred.height)
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .onAppear {
            vm.installSearchKeyMonitorIfNeeded()
        }
        .onDisappear {
            vm.removeSearchKeyMonitor()
        }
        .onChange(of: isSearchFieldFocused) { focused in
            vm.isSearchFieldFocused = focused
        }
        .onChange(of: vm.focusSearchRequestToken) { _ in
            isSearchFieldFocused = true
        }
        .onChange(of: vm.blurSearchRequestToken) { _ in
            isSearchFieldFocused = false
        }
        .onChange(of: vm.searchText) { newQuery in
            vm.syncSearchSelection(for: newQuery)
        }
    }

    // MARK: - Sidebar
    @ViewBuilder
    private var sidebarView: some View {
        let isSearching = !SettingsSearchIndex.queryTokens(for: vm.searchText).isEmpty
        let searchGroups = isSearching ? SettingsSearchIndex.searchGroups(query: vm.searchText) : []

        VStack(spacing: Space.zero) {
            sidebarSearchHeader
            #if IRIS_SANDBOX
            SandboxSettingsItem()
            #endif

            ZStack {
                normalSidebarList
                    .opacity(isSearching ? 0 : 1)
                    .allowsHitTesting(!isSearching)
                    .accessibilityHidden(isSearching)

                if isSearching {
                    searchResultsSidebarList(groups: searchGroups)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var normalSidebarList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.tight) {
                sidebarRow(for: .general)
                sidebarHeading("Reminders")
                sidebarRow(for: .screenBreaks)
                sidebarRow(for: .plannedBreaks)
                sidebarRow(for: .wellness)
                sidebarRow(for: .smartPause)
                sidebarHeading("Preferences")
                sidebarRow(for: .sounds)
                #if !IRIS_SANDBOX
                sidebarRow(for: .lockScreen)
                #endif
                sidebarHeading("Iris")
                sidebarRow(for: .stats)
                sidebarRow(for: .about)
            }
            .padding(.horizontal, Space.small)
            .padding(.vertical, Space.small)
        }
    }

    private func sidebarHeading(_ title: String) -> some View {
        Text(title).font(TypeStyle.caption)
            .foregroundStyle(appearance.secondary)
            .padding(.leading, Space.small).padding(.top, Space.small).padding(.bottom, Space.tight)
            .accessibilityAddTraits(.isHeader)
    }

    private var sidebarSearchHeader: some View {
        VStack(spacing: Space.zero) {
            HStack(spacing: Space.small) {
                Image(systemName: "magnifyingglass")
                    .font(TypeStyle.caption)
                    .foregroundStyle(isSearchFieldFocused ? appearance.accent : appearance.secondary)
                    .accessibilityHidden(true)

                TextField("Search settings…", text: $vm.searchText)
                    .textFieldStyle(.plain)
                    .font(TypeStyle.body)
                    .focused($isSearchFieldFocused)
                    .onSubmit {
                        vm.activateSelectedOrTopSearchResult(settings: settings)
                    }
                    .accessibilityLabel("Search settings")
                    .accessibilityHint("Filter and jump to any setting option. Press Command F to focus.")

                if !vm.searchText.isEmpty {
                    Button(action: {
                        vm.clearSearch()
                        isSearchFieldFocused = true
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear settings search")
                } else if !isSearchFieldFocused {
                    Text("⌘F")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                        .padding(.horizontal, Space.tight)
                        .padding(.vertical, Space.tight)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                                .fill(appearance.primary.opacity(Layout.faint))
                        )
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Space.small)
            .padding(.vertical, Space.small)
            .background(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .fill(appearance.settingsGroup)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .stroke(
                        isSearchFieldFocused
                            ? appearance.accent.opacity(Layout.strong)
                            : appearance.separator,
                        lineWidth: isSearchFieldFocused ? Layout.focus : appearance.lineWidth
                    )
            )
            .padding(.horizontal, Space.regular)
            .padding(.top, Space.regular)
            .padding(.bottom, Space.small)
        }
    }

    @ViewBuilder
    private func searchResultsSidebarList(groups: [SettingsSearchGroup]) -> some View {
        if groups.isEmpty {
            VStack(spacing: Space.small) {
                Spacer()
                Image(systemName: "magnifyingglass")
                    .font(TypeStyle.title)
                    .foregroundStyle(appearance.secondary)
                    .accessibilityHidden(true)
                Text("No matching settings")
                    .font(TypeStyle.action)
                    .foregroundStyle(appearance.primary)
                Text("Try \"break\", \"sound\", \"streak\", or \"haptics\".")
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Space.regular)

                Button("Clear search") {
                    vm.clearSearch()
                    isSearchFieldFocused = true
                }
                .font(TypeStyle.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: Space.regular) {
                        ForEach(groups) { group in
                            VStack(alignment: .leading, spacing: Space.tight) {
                                HStack(spacing: Space.small) {
                                    Image(systemName: group.section.icon)
                                        .font(IrisDesign.Icon.inline)
                                        .foregroundStyle(appearance.accent)
                                        .accessibilityHidden(true)

                                    Text(group.section.rawValue)
                                        .font(TypeStyle.caption)
                                        .foregroundStyle(appearance.secondary)
                                }
                                .padding(.horizontal, Space.tight)
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isHeader)

                                ForEach(group.items) { item in
                                    searchResultRow(item: item, sectionTitle: group.section.rawValue)
                                        .id(item.id)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Space.small)
                    .padding(.vertical, Space.small)
                }
                .onChange(of: vm.selectedSearchItemID) { targetID in
                    guard let targetID else { return }
                    performScroll(proxy: proxy, to: targetID)
                }
            }
        }
    }

    private func searchResultRow(item: SettingsSearchItem, sectionTitle: String) -> some View {
        let isSelected = vm.selectedSearchItemID == item.id
        let resultTint = appearance.accent

        return Button(action: {
            vm.selectedSearchItemID = item.id
            vm.navigate(to: item, settings: settings)
        }) {
            VStack(alignment: .leading, spacing: Space.tight) {
                Text(item.title)
                    .font(TypeStyle.action)
                    .foregroundStyle(appearance.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                Text(item.subtitle)
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Space.small)
            .padding(.vertical, Space.small)
            .background(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .fill(isSelected ? resultTint.opacity(Layout.tinted) : IrisDesign.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .stroke(isSelected ? resultTint.opacity(Layout.muted) : IrisDesign.clear, lineWidth: appearance.lineWidth)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title), in \(sectionTitle), \(item.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func performScroll(proxy: ScrollViewProxy, to anchorID: String) {
        if reduceMotion {
            proxy.scrollTo(anchorID, anchor: .center)
        } else {
            withAnimation(IrisDesign.Motion.transition) {
                proxy.scrollTo(anchorID, anchor: .center)
            }
        }
    }

    private func searchableScrollView<Content: View>(
        for section: SettingsSidebarSection,
        expectedCustomizeScreen: Bool? = nil,
        showsIndicators: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: showsIndicators) {
                content()
            }
            .onChange(of: vm.pendingScrollRequest) { request in
                performScrollIfMatching(request: request, section: section, expectedCustomizeScreen: expectedCustomizeScreen, proxy: proxy)
            }
            .onAppear {
                performScrollIfMatching(request: vm.pendingScrollRequest, section: section, expectedCustomizeScreen: expectedCustomizeScreen, proxy: proxy)
            }
        }
    }

    private func performScrollIfMatching(
        request: SettingsSearchScrollRequest?,
        section: SettingsSidebarSection,
        expectedCustomizeScreen: Bool?,
        proxy: ScrollViewProxy
    ) {
        guard let request, request.section == section else { return }
        if let expectedCustomizeScreen, vm.showCustomizeBreakScreen != expectedCustomizeScreen {
            return
        }

        let requestID = request.id
        let anchorID = request.anchorID
        DispatchQueue.main.async {
            guard vm.pendingScrollRequest?.id == requestID,
                  vm.selectedSection == section else { return }
            if let expectedCustomizeScreen, vm.showCustomizeBreakScreen != expectedCustomizeScreen {
                return
            }
            performScroll(proxy: proxy, to: anchorID)
            vm.pendingScrollRequest = nil
        }
    }

    private func sidebarRow(for section: SettingsSidebarSection) -> some View {
        let active = section == vm.selectedSection
        let accent = appearance.accent
        return Button {
            vm.selectedSection = section
            vm.showCustomizeBreakScreen = false
        } label: {
            HStack(spacing: Space.small) {
                Image(systemName: section.icon)
                    .font(IrisDesign.Icon.inline)
                    .foregroundStyle(active ? accent : appearance.secondary)
                    .frame(width: Layout.icon)
                    .accessibilityHidden(true)
                Text(section.rawValue)
                    .font(active ? TypeStyle.action : TypeStyle.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Space.small)
            .frame(maxWidth: .infinity, minHeight: Layout.row, alignment: .leading)
            .background(active ? appearance.highlight : IrisDesign.clear, in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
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
            #if IRIS_SANDBOX
            EmptyView()
            #else
            lockScreenDetail
            #endif
        case .smartPause:
            smartPauseDetail
        case .sounds:
            soundsDetail
                .onAppear {
                    if vm.isWindowOpen { videoDetector.startMonitoring() }
                }
                .onDisappear { videoDetector.stopMonitoring() }
                .onChange(of: vm.isWindowOpen) { visible in
                    if visible { videoDetector.startMonitoring() }
                    else { videoDetector.stopMonitoring() }
                }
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
        VStack(alignment: .leading, spacing: Space.small) {
            HStack(spacing: Space.small) {
                if let icon {
                    Image(systemName: icon)
                        .font(IrisDesign.Icon.inline)
                        .foregroundStyle(appearance.accent)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(TypeStyle.action)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.leading, Space.tight)

            VStack(alignment: .leading, spacing: Space.small) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.regular)
            .background(appearance.settingsGroup, in: Layout.group)
            .overlay(Layout.group.strokeBorder(appearance.groupEdge, lineWidth: appearance.lineWidth)
                .allowsHitTesting(false))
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
        searchableScrollView(for: .screenBreaks, expectedCustomizeScreen: false) {
            VStack(alignment: .leading, spacing: Space.large) {
                VStack(alignment: .leading, spacing: Space.small) {
                    Text("Screen Breaks").font(TypeStyle.title).accessibilityAddTraits(.isHeader)
                    Text("Choose how often to rest. Changes apply to the next interval.")
                        .foregroundStyle(appearance.secondary)
                }

                settingsCard(title: "Break schedule") {
                    durationRow("Short break every", $settings.shortBreakInterval, range: 1...720)
                        .settingsSearchAnchor("screenBreaks.shortBreakInterval", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    durationRow("Rest for", $settings.shortBreakDuration, range: 5...600, seconds: true)
                        .settingsSearchAnchor("screenBreaks.shortBreakDuration", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Divider()
                    VStack(spacing: Space.small) {
                        durationRow("Long break every", $settings.longBreakInterval, range: 5...1440)
                        durationRow("Rest for", $settings.longBreakDuration, range: 1...60)
                        if settings.longBreakInterval < settings.shortBreakInterval + 180 {
                            Text("Long breaks need at least 3 extra minutes. Iris will wait \(Int(settings.shortBreakInterval / 60) + 3) minutes.")
                                .font(TypeStyle.body).foregroundStyle(appearance.secondary)
                        }
                    }
                    .settingsSearchAnchor("screenBreaks.longBreaks", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }

                settingsCard(title: "Break controls") {
                    Picker("Mode", selection: $settings.discipline) {
                        ForEach(DisciplineLevel.allCases, id: \.self) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .settingsSearchAnchor("screenBreaks.enforcement", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Text(settings.discipline.description).font(TypeStyle.body).foregroundStyle(appearance.secondary)
                    Divider()
                    HStack {
                        Text("Daily snooze limit")
                        Spacer()
                        Text("\(stats.snoozesUsedToday) used today").foregroundStyle(appearance.secondary).padding(.trailing, Space.small)
                        Stepper("\(settings.dailySnoozeLimit)", value: $settings.dailySnoozeLimit, in: 0...20)
                            .accessibilityLabel("Daily snooze limit")
                    }
                    .disabled(settings.discipline == .strict)
                    .settingsSearchAnchor("screenBreaks.snoozesAllowed", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    HStack {
                        Text("Double Escape in Firm mode")
                        Spacer()
                        Picker("Double Escape", selection: $settings.doubleEscapeAction) {
                            Text("Snooze 5 minutes").tag("snooze5m")
                            Text("Skip break").tag("skip")
                            Text("Do nothing").tag("none")
                        }.labelsHidden().frame(width: Layout.menu)
                    }
                    .disabled(settings.discipline != .firm)
                    .settingsSearchAnchor("screenBreaks.doubleEscape", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Toggle("Allow ending a break in the last 5 seconds", isOn: $settings.endBreakEarlyIfNearlyDone)
                        .disabled(settings.discipline == .strict)
                        .settingsSearchAnchor("screenBreaks.endBreakEarly", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }

                settingsCard(title: "Appearance") {
                    Button { vm.showCustomizeBreakScreen = true } label: {
                        HStack {
                            Label("Customize break screen", systemImage: "paintpalette")
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(appearance.secondary)
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .settingsSearchAnchor("screenBreaks.customizeBreakScreen", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Divider()
                    Toggle("Show the breathing guide during breaks", isOn: $settings.showBreathingGuide)
                        .settingsSearchAnchor("screenBreaks.breathingGuide", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Divider()
                    Toggle("Light up screen edges before a break", isOn: $settings.screenEdgeGlowEnabled)
                        .settingsSearchAnchor("screenBreaks.edgeGlowEnabled", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    if settings.screenEdgeGlowEnabled {
                        HStack {
                            Picker("Warning", selection: $settings.screenEdgeGlowLeadTime) {
                                ForEach([5, 10, 15, 20, 30, 45, 60, 90, 120], id: \.self) { seconds in
                                    Text("\(seconds) seconds before").tag(seconds)
                                }
                            }
                            .settingsSearchAnchor("screenBreaks.edgeGlowLeadTime", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                            Button(glowController.isPreviewing ? "Stop preview" : "Preview") {
                                if glowController.isPreviewing { glowController.cancelPreview() }
                                else { glowController.previewGlow(duration: 4) }
                            }
                            .settingsSearchAnchor("screenBreaks.edgeGlowPreview", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                        }
                    }
                }
            }
            .padding(Space.large)
        }
    }

    private func durationRow(_ title: String, _ duration: Binding<TimeInterval>, range: ClosedRange<Int>, seconds: Bool = false) -> some View {
        let unit = seconds ? 1 : 60
        let value = Binding<Int>(
            get: { Int(duration.wrappedValue) / unit },
            set: { duration.wrappedValue = Double(min(range.upperBound, max(range.lowerBound, $0)) * unit) }
        )
        return HStack(spacing: Space.small) {
            Text(title)
            Spacer()
            TextField(title, value: value, format: .number.grouping(.never))
                .multilineTextAlignment(.trailing).frame(width: Layout.field)
            Stepper(title, value: value, in: range).labelsHidden()
            Text(seconds ? "sec" : "min").frame(width: Layout.unit, alignment: .leading).foregroundStyle(appearance.secondary)
        }
    }

    // MARK: - Customize Break Screen View (Tactile Textures & Appearance)
    private var customizeBreakScreenView: some View {
        searchableScrollView(for: .screenBreaks, expectedCustomizeScreen: true) {
            VStack(alignment: .leading, spacing: Space.large) {
                // Back Button & Header
                HStack(spacing: Space.small) {
                    Button(action: {
                        vm.showCustomizeBreakScreen = false
                    }) {
                        HStack(spacing: Space.tight) {
                            Image(systemName: "chevron.left")
                            Text("Screen Breaks")
                        }
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.accent)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        TimerManager.shared.triggerBreak(type: .shortBreak)
                    } label: {
                        Label("Show Preview", systemImage: "play.fill")
                    }
                    .settingsAction(appearance, prominent: true)
                    .settingsSearchAnchor("customize.previewBreak", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }

                VStack(alignment: .leading, spacing: Space.tight) {
                    Text("Customize Break Screen")
                        .font(TypeStyle.title).accessibilityAddTraits(.isHeader)
                    Text("Choose a background, texture and lighting for your breaks.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)
                }

                // Appearance & Break Style
                settingsCard(title: "Background Style") {
                    HStack {
                        Text("Break style")
                            .font(TypeStyle.body)
                        Spacer()
                        Picker("Break style", selection: $settings.breakStyle) {
                            Text("Split the screen ↕").tag("splitScreen")
                            Text("Apple Liquid Glass").tag("liquidGlass")
                        }
                        .labelsHidden()
                        .frame(width: Layout.picker)
                    }
                }
                .settingsSearchAnchor("customize.backgroundStyle", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

                // Ambient Visual Theme (when Apple Liquid Glass is selected)
                if settings.breakStyle == "liquidGlass" {
                    settingsCard(title: "Ambient Background") {
                        Picker("Theme", selection: $settings.ambientVisual) {
                            Text("Horizon").tag("horizon")
                            Text("Liquid Glass").tag("liquid-glass")
                            Text("Aurora").tag("aurora")
                            Text("Waves").tag("waves")
                            Text("Fireflies").tag("fireflies")
                            Text("Minimal").tag("minimal")
                        }
                        .pickerStyle(.menu)
                    }
                    .settingsSearchAnchor("customize.ambientBackground", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
                }

                // Tactile Textures Selector (Split Screen)
                if settings.breakStyle == "splitScreen" {
                    settingsCard(title: "Texture") {
                        // Texture Cards Row (Linen, Leather, Cutting Mat, Brushed Metal)
                        HStack(spacing: Space.small) {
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
                        .frame(height: Layout.preview)

                        // Color variants for Leather & Cutting Mat
                        if settings.screenTexture == "leather" {
                            HStack(spacing: Space.small) {
                                Text("Color")
                                    .font(TypeStyle.body)
                                    .foregroundStyle(appearance.secondary)

                                Spacer()

                                colorDot(name: "tan", color: Layout.sand)
                                colorDot(name: "black", color: Layout.carbon)
                                colorDot(name: "blue", color: Layout.ocean)
                            }
                            .padding(.top, Space.tight)
                        } else if settings.screenTexture == "cuttingmat" {
                            HStack(spacing: Space.small) {
                                Text("Color")
                                    .font(TypeStyle.body)
                                    .foregroundStyle(appearance.secondary)

                                Spacer()

                                colorDot(name: "green", color: Layout.forest)
                                colorDot(name: "gray", color: Layout.slate)
                                colorDot(name: "purple", color: Layout.plum)
                            }
                            .padding(.top, Space.tight)
                        }
                    }
                    .settingsSearchAnchor("customize.texture", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
                }

                // Screen Edge Glow Warning
                settingsCard(title: "Screen Edge Glow Warning") {
                    HStack(spacing: Space.small) {
                        ZStack {
                            RoundedRectangle(cornerRadius: Radius.small)
                                .fill(appearance.accent)
                                .frame(width: Layout.glyph, height: Layout.glyph)
                            Image(systemName: "sparkles")
                                .font(TypeStyle.caption)
                                .foregroundStyle(Layout.white)
                        }

                        VStack(alignment: .leading, spacing: Space.tight) {
                            Text("Screen edge glow warning")
                                .font(TypeStyle.body)
                                .foregroundStyle(appearance.primary)
                            Text("Pulse an ambient cyan glow around the display edges before a break begins")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }

                        Spacer()

                        Toggle("Screen edge glow", isOn: $settings.screenEdgeGlowEnabled)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.screenEdgeGlowEnabled.toggle()
                    }

                    if settings.screenEdgeGlowEnabled {
                        Divider().padding(.vertical, Space.tight)

                        HStack {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Warning lead time")
                                    .font(TypeStyle.body)
                                Text("Start border glow ahead of each scheduled break")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }

                            Spacer()

                            Picker("Glow lead time", selection: $settings.screenEdgeGlowLeadTime) {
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
                            .frame(width: Layout.picker)
                        }

                        Divider().padding(.vertical, Space.tight)

                        HStack {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Preview border glow")
                                    .font(TypeStyle.body)
                                Text("Test how the ambient edge glow appears on your display")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }

                            Spacer()

                            Button(action: {
                                if glowController.isPreviewing {
                                    glowController.cancelPreview()
                                } else {
                                    glowController.previewGlow(duration: 4.0)
                                }
                            }) {
                                HStack(spacing: Space.small) {
                                    Image(systemName: glowController.isPreviewing ? "stop.fill" : "play.fill")
                                    Text(glowController.isPreviewing ? "Hide Preview" : "Preview Glow")
                                }
                                .font(TypeStyle.body)
                                .foregroundStyle(glowController.isPreviewing ? appearance.danger : appearance.accent)
                                .padding(.horizontal, Space.small)
                                .padding(.vertical, Space.tight)
                                .background(
                                    RoundedRectangle(cornerRadius: Radius.small)
                                        .fill(glowController.isPreviewing ? appearance.danger.opacity(Layout.wash) : appearance.accent.opacity(Layout.wash))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.large)
        }
    }

    private func textureCard<V: View>(id: String, title: String, @ViewBuilder view: () -> V) -> some View {
        let isSelected = settings.screenTexture.lowercased() == id.lowercased()

        return Button(action: {
            settings.screenTexture = id
        }) {
            VStack(spacing: Space.small) {
                view()
                    .frame(height: Layout.orb)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.small))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.small)
                            .stroke(isSelected ? appearance.accent : Layout.white.opacity(Layout.wash), lineWidth: isSelected ? Layout.focus : appearance.lineWidth)
                    )

                Text(title)
                    .font(isSelected ? TypeStyle.action : TypeStyle.body)
                    .foregroundStyle(isSelected ? appearance.primary : appearance.secondary)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .buttonStyle(.plain)
    }

    private func colorDot(name: String, color: Color) -> some View {
        let isSelected = settings.textureColor.lowercased() == name.lowercased()

        return Button(action: {
            settings.textureColor = name
        }) {
            Circle()
                .fill(color)
                .frame(width: Layout.icon, height: Layout.icon)
                .overlay(
                    Circle()
                        .stroke(isSelected ? appearance.accent : Layout.white.opacity(Layout.shade), lineWidth: isSelected ? Layout.focus : appearance.lineWidth)
                )
        }
        .accessibilityLabel(name.capitalized)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
        searchableScrollView(for: .plannedBreaks) {
            VStack(alignment: .leading, spacing: Space.large) {
                VStack(alignment: .leading, spacing: Space.small) {
                    Text("Planned Breaks")
                        .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                    Text("Choose a time for lunch, a walk or another routine. Planned breaks can run even when the timer is off. Pausing the timer also pauses planned breaks.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)
                        .lineSpacing(Space.tight)
                }

                settingsCard(title: "Scheduled Breaks") {
                    ForEach($settings.plannedBreaks) { $pb in
                        VStack(spacing: Space.small) {
                            HStack(spacing: Space.small) {
                                Toggle("Enable \(pb.name)", isOn: $pb.isEnabled)
                                    .labelsHidden()

                                Image(systemName: pb.icon)
                                    .font(TypeStyle.body)
                                    .frame(width: Layout.thumbnail)
                                    .foregroundStyle(appearance.accent)

                                VStack(alignment: .leading, spacing: Space.tight) {
                                    Text(pb.name)
                                        .font(TypeStyle.action)

                                    Text("\(pb.timeString) for \(pb.durationMinutes) mins • \(daysSummary(pb.repeatDays))")
                                        .font(TypeStyle.caption)
                                        .foregroundStyle(appearance.secondary)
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
                                        .font(TypeStyle.body)
                                        .foregroundStyle(vm.editingPlannedBreakId == pb.id ? appearance.accent : appearance.secondary)
                                        .padding(Space.tight)
                                        .background(
                                            RoundedRectangle(cornerRadius: Radius.small)
                                                .fill(vm.editingPlannedBreakId == pb.id ? appearance.accent.opacity(Layout.wash) : IrisDesign.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Edit \(pb.name)")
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
                                        .font(TypeStyle.body)
                                        .foregroundStyle(appearance.danger)
                                        .padding(Space.tight)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Delete \(pb.name)")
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
                        Button {
                            vm.cancelEditing()
                            vm.isAddingPlannedBreak = true
                        } label: {
                            Label("Add Planned Break", systemImage: "plus")
                        }
                        .padding(.top, Space.tight)
                        .settingsSearchAnchor("plannedBreaks.addBreak", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    }
                }
                .settingsSearchAnchor("plannedBreaks.scheduled", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
            .padding(Space.large)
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
        VStack(alignment: .leading, spacing: Space.regular) {
            Text(title)
                .font(TypeStyle.action)
                .foregroundStyle(appearance.primary)

            // Name
            VStack(alignment: .leading, spacing: Space.tight) {
                Text("Break Name:")
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)
                TextField("e.g. Lunch Break, Gym, Afternoon Walk", text: name)
                    .accessibilityLabel("Break name")
                    .textFieldStyle(.roundedBorder)
            }

            // Time & Duration
            HStack(spacing: Space.large) {
                VStack(alignment: .leading, spacing: Space.tight) {
                    Text("Starts At (24h):")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                    TextField("13:00", text: time)
                        .accessibilityLabel("Start time, 24-hour clock")
                        .textFieldStyle(.roundedBorder)
                        .frame(width: Layout.preview)
                }

                VStack(alignment: .leading, spacing: Space.tight) {
                    Text("Duration:")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                    Picker("Break duration", selection: duration) {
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
                    .frame(width: Layout.time)
                }
                Spacer()
            }

            // Icon Picker
            VStack(alignment: .leading, spacing: Space.small) {
                Text("Icon:")
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)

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

                HStack(spacing: Space.small) {
                    ForEach(availableIcons, id: \.self) { sym in
                        Button(action: {
                            icon.wrappedValue = sym
                        }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: Radius.small)
                                    .fill(icon.wrappedValue == sym ? appearance.accent.opacity(Layout.tinted) : appearance.control)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Radius.small)
                                            .stroke(icon.wrappedValue == sym ? appearance.accent : appearance.separator, lineWidth: appearance.lineWidth)
                                    )
                                Image(systemName: sym)
                                    .font(TypeStyle.body)
                                    .foregroundStyle(icon.wrappedValue == sym ? appearance.accent : appearance.secondary)
                            }
                            .frame(width: Layout.target, height: Layout.target)
                        }
                        .accessibilityAddTraits(icon.wrappedValue == sym ? .isSelected : [])
                        .buttonStyle(.plain)
                    }
                }
            }

            // Days of the Week
            VStack(alignment: .leading, spacing: Space.small) {
                HStack {
                    Text("Repeat on:")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                    Spacer()
                    Button("Every Day") {
                        days.wrappedValue = [1, 2, 3, 4, 5, 6, 7]
                    }
                    .font(TypeStyle.caption)
                    .buttonStyle(.link)

                    Text("•").font(TypeStyle.caption).foregroundStyle(appearance.secondary)

                    Button("Weekdays") {
                        days.wrappedValue = [1, 2, 3, 4, 5]
                    }
                    .font(TypeStyle.caption)
                    .buttonStyle(.link)

                    Text("•").font(TypeStyle.caption).foregroundStyle(appearance.secondary)

                    Button("Weekends") {
                        days.wrappedValue = [6, 7]
                    }
                    .font(TypeStyle.caption)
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

                HStack(spacing: Space.small) {
                    ForEach(dayLabels, id: \.0) { num, label in
                        plannedBreakDayChip(num: num, label: label, days: days)
                    }
                }
            }

            let validTime = PlannedBreak.normalizedTime(time.wrappedValue) != nil
            HStack(spacing: Space.small) {
                if !validTime || days.wrappedValue.isEmpty {
                    Text(validTime ? "Choose at least one day." : "Enter a time from 00:00 to 23:59.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)
                }
                Spacer()
                Button("Cancel", action: onCancel)
                Button(saveButtonTitle, action: onSave)
                    .disabled(!validTime || days.wrappedValue.isEmpty)
                    .settingsAction(appearance, prominent: true)
            }
            .padding(.top, Space.tight)
        }
        .padding(Space.regular)
        .background(
            RoundedRectangle(cornerRadius: Radius.medium)
                .fill(appearance.control)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium)
                .stroke(appearance.separator, lineWidth: appearance.lineWidth)
        )
    }

    private func plannedBreakDayChip(num: Int, label: String, days: Binding<[Int]>) -> some View {
        let isSelected = days.wrappedValue.contains(num)
        let fillColor: Color = isSelected ? appearance.highlight : appearance.control
        let strokeColor: Color = isSelected ? appearance.accent : appearance.separator

        return Button(action: {
            if isSelected {
                days.wrappedValue.removeAll { $0 == num }
            } else {
                days.wrappedValue.append(num)
                days.wrappedValue.sort()
            }
        }) {
            Text(label)
                .font(isSelected ? TypeStyle.action : TypeStyle.body)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.tight)
                .background(
                    RoundedRectangle(cornerRadius: Radius.small)
                        .fill(fillColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.small)
                        .stroke(strokeColor, lineWidth: appearance.lineWidth)
                )
                .foregroundStyle(isSelected ? appearance.accent : appearance.secondary)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .buttonStyle(.plain)
    }

    // MARK: - 3. Wellness Reminders & Animation Styles
    private var wellnessDetail: some View {
        searchableScrollView(for: .wellness) {
            VStack(alignment: .leading, spacing: Space.large) {
                VStack(alignment: .leading, spacing: Space.small) {
                    Text("Wellness Reminders")
                        .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                    Text("Choose which reminders to see and how they appear.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)
                }

                // 2-Style Reminder Animation Selector (Glass Pill, Glass Orb)
                settingsCard(title: "Reminder Animation Style") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            ForEach(ReminderAnimationStyle.allCases) { style in
                                reminderStyleTile(style: style)
                            }
                        }

                        Divider().opacity(Layout.shade)

                        Toggle(isOn: $settings.holdToConfirmEnabled) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Hold to confirm")
                                    .font(TypeStyle.body)
                                Text("Require pressing and holding the circular confirm button briefly instead of clicking once (used by Glass Pill)")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .toggleStyle(.switch)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("wellness.holdToConfirm", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider().opacity(Layout.shade)

                        HStack(spacing: Space.small) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Glass Pill & Orb palette")
                                    .font(TypeStyle.body)
                                Text("Uses your Iris color theme by default, or switch to Reference for side-by-side comparison")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Picker("Reminder palette", selection: $settings.orbColorPreset) {
                                ForEach(OrbColorPreset.allCases) { preset in
                                    Text(preset.title).tag(preset)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: Layout.picker)
                        }
                        .settingsSearchAnchor("wellness.orbColorPreset", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Toggle(isOn: $settings.orbPopHapticEnabled) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Orb pop haptic tick")
                                    .font(TypeStyle.body)
                                Text("Play a subtle trackpad tick as the orb pops in (respects Trackpad Haptics)")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .toggleStyle(.switch)
                        .disabled(!settings.trackpadHapticsEnabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("wellness.orbPopHaptic", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider().opacity(Layout.shade)

                        let currentMetrics = WellnessPopupMetrics(scale: settings.wellnessPopupScale)
                        VStack(alignment: .leading, spacing: Space.small) {
                            HStack {
                                Text("Popup size")
                                    .font(TypeStyle.body)
                                Spacer()
                                Text("\(Int(round(currentMetrics.pillHeight)))pt pill · \(Int(round(settings.wellnessPopupScale * 100)))% · \(Int(round(currentMetrics.orbDiameter)))pt orb")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.accent)
                            }

                            Picker("Preset", selection: $settings.wellnessPopupSize) {
                                Text("Small (44)").tag(WellnessPopupSize.small)
                                Text("Medium (52)").tag(WellnessPopupSize.medium)
                                Text("Large (64)").tag(WellnessPopupSize.large)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()

                            HStack(spacing: Space.small) {
                                Image(systemName: "square")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)

                                Slider(
                                    value: $settings.wellnessPopupScale,
                                    in: WellnessPopupMetrics.minScale...WellnessPopupMetrics.maxScale,
                                    step: 0.05
                                )
                                .accessibilityLabel("Reminder size")

                                Image(systemName: "square")
                                    .font(TypeStyle.heading)
                                    .foregroundStyle(appearance.secondary)

                                if abs(settings.wellnessPopupScale - 1.0) > 0.01 {
                                    Button("Reset") {
                                        settings.wellnessPopupScale = 1.0
                                    }
                                    .font(TypeStyle.caption)
                                }
                            }
                        }
                        .settingsSearchAnchor("wellness.popupSize", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        VStack(alignment: .leading, spacing: Space.small) {
                            HStack {
                                Text("On-screen time")
                                    .font(TypeStyle.body)
                                Spacer()
                                let secs = Int(round(settings.wellnessPopupDuration))
                                Text(secs == 3 ? "3s (Storyboard)" : "\(secs)s")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.accent)
                            }

                            HStack(spacing: Space.small) {
                                Image(systemName: "timer")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)

                                Text("1s")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)

                                Slider(
                                    value: $settings.wellnessPopupDuration,
                                    in: WellnessPopupMetrics.minDuration...WellnessPopupMetrics.maxDuration,
                                    step: 1.0
                                )
                                .accessibilityLabel("On-screen time")

                                Text("30s")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }

                            Text("How long reminders and previews stay before playing the closing animation (pauses while hovered)")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .settingsSearchAnchor("wellness.onScreenTime", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider().opacity(Layout.shade)

                        // Quick Test Strip for All 5 Actions
                        VStack(alignment: .leading, spacing: Space.small) {
                            Text("Preview popup in \(settings.reminderStyle.title):")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.small), count: 3),
                                      spacing: Space.small) {
                                Button {
                                    wellness.triggerAllRemindersPreview()
                                } label: {
                                    Label("All 5 Popups", systemImage: "sparkles")
                                }
                                Button {
                                    wellness.triggerWaterReminder(isPreview: true)
                                } label: {
                                    Label("Water", systemImage: "drop")
                                }
                                Button {
                                    wellness.triggerPostureReminder(isPreview: true)
                                } label: {
                                    Label("Posture", systemImage: "figure.stand")
                                }
                                Button {
                                    wellness.triggerBlinkReminder(isPreview: true)
                                } label: {
                                    Label("Blink", systemImage: "eye")
                                }
                                Button {
                                    wellness.triggerStretchReminder(isPreview: true)
                                } label: {
                                    Label("Stretch", systemImage: "figure.walk")
                                }
                                Button {
                                    wellness.triggerDeepBreathReminder(isPreview: true)
                                } label: {
                                    Label("Breath", systemImage: "wind")
                                }
                                if !parkedOrbs.entries.isEmpty {
                                    Button("Clear Parked (\(parkedOrbs.entries.count))") {
                                        parkedOrbs.dismissAll()
                                    }
                                    .font(TypeStyle.caption)
                                }
                            }
                        }
                    }
                }
                .settingsSearchAnchor("wellness.animationStyle", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

                // Popup Screen Position (Vertical & Horizontal Sliders)
                popupPositionCard

                // Pure SwiftUI Canvas & Spring Motion Studio (zero fake external libraries)
                settingsCard(title: "Animation preview") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        Text("Choose an icon to preview a reminder.")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)

                        HStack(spacing: Space.small) {
                            // Chevron-Eye Blink Scene (Blink twice -> Happy arcs)
                            VStack(spacing: Space.small) {
                                Button(action: {
                                    wellness.triggerBlinkReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Layout.night)
                                        .frame(width: Layout.orb, height: Layout.orb)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "blink", size: Layout.glyph, tintColor: Layout.white, isActive: vm.isWindowOpen && !reduceMotion)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Preview blink reminder")

                                Text("Blink Chevrons")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Water Droplet Fill Preview
                            VStack(spacing: Space.small) {
                                Button(action: {
                                    wellness.triggerWaterReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Layout.night)
                                        .frame(width: Layout.orb, height: Layout.orb)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "water", size: Layout.glyph, tintColor: Layout.sky, isActive: vm.isWindowOpen && !reduceMotion)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Preview water reminder")

                                Text("Water")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Posture Lift Arrow Preview
                            VStack(spacing: Space.small) {
                                Button(action: {
                                    wellness.triggerPostureReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Layout.night)
                                        .frame(width: Layout.orb, height: Layout.orb)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "posture", size: Layout.glyph, tintColor: Layout.emerald, isActive: vm.isWindowOpen && !reduceMotion)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Preview posture reminder")

                                Text("Posture")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Breathing Concentric Pulse Preview
                            VStack(spacing: Space.small) {
                                Button(action: {
                                    wellness.triggerDeepBreathReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Layout.night)
                                        .frame(width: Layout.orb, height: Layout.orb)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "breath", size: Layout.glyph, tintColor: Layout.emerald, isActive: vm.isWindowOpen && !reduceMotion)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Preview breathing reminder")

                                Text("Breath")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .frame(maxWidth: .infinity)

                            // Overhead Stretch Lift Preview
                            VStack(spacing: Space.small) {
                                Button(action: {
                                    wellness.triggerStretchReminder(isPreview: true)
                                }) {
                                    Circle()
                                        .fill(Layout.night)
                                        .frame(width: Layout.orb, height: Layout.orb)
                                        .overlay(
                                            OrbAnimatedGlyphView(kind: "stretch", size: Layout.glyph, tintColor: Layout.gold, isActive: vm.isWindowOpen && !reduceMotion)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Preview stretch reminder")

                                Text("Stretch")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.vertical, Space.small)
                    }
                }
                .settingsSearchAnchor("wellness.motionPreview", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
                            .accessibilityLabel("Water reminder interval")
                            .frame(width: Layout.slider)
                            Text("\(Int(ceil(settings.waterReminderInterval / 60))) min")
                                .frame(width: Layout.readout, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button {
                                wellness.triggerWaterReminder(isPreview: true)
                            } label: {
                                Label("Preview Hydration Popup", systemImage: "play.fill")
                            }
                            .font(TypeStyle.caption)
                        }
                    }
                }
                .settingsSearchAnchor("wellness.water", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
                            .accessibilityLabel("Posture reminder interval")
                            .frame(width: Layout.slider)
                            Text("\(Int(ceil(settings.postureReminderInterval / 60))) min")
                                .frame(width: Layout.readout, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button {
                                wellness.triggerPostureReminder(isPreview: true)
                            } label: {
                                Label("Preview Posture Popup", systemImage: "play.fill")
                            }
                            .font(TypeStyle.caption)
                        }
                    }
                }
                .settingsSearchAnchor("wellness.posture", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
                            .accessibilityLabel("Blink reminder interval")
                            .frame(width: Layout.slider)
                            Text("\(Int(ceil(settings.blinkReminderInterval / 60))) min")
                                .frame(width: Layout.readout, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button {
                                wellness.triggerBlinkReminder(isPreview: true)
                            } label: {
                                Label("Preview Blink Popup", systemImage: "play.fill")
                            }
                            .font(TypeStyle.caption)
                        }
                    }
                }
                .settingsSearchAnchor("wellness.blink", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
                            .accessibilityLabel("Stretch reminder interval")
                            .frame(width: Layout.slider)
                            Text("\(Int(ceil(settings.stretchReminderInterval / 60))) min")
                                .frame(width: Layout.readout, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button {
                                wellness.triggerStretchReminder(isPreview: true)
                            } label: {
                                Label("Preview Stretch Popup", systemImage: "play.fill")
                            }
                            .font(TypeStyle.caption)
                        }
                    }
                }
                .settingsSearchAnchor("wellness.stretch", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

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
                            .accessibilityLabel("Breathing reminder interval")
                            .frame(width: Layout.slider)
                            Text("\(Int(ceil(settings.deepBreathReminderInterval / 60))) min")
                                .frame(width: Layout.readout, alignment: .trailing)
                        }

                        HStack {
                            Spacer()
                            Button {
                                wellness.triggerDeepBreathReminder(isPreview: true)
                            } label: {
                                Label("Preview Deep Breath Popup", systemImage: "play.fill")
                            }
                            .font(TypeStyle.caption)
                        }
                    }
                }
                .settingsSearchAnchor("wellness.breath", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.large)
        }
    }

    private func reminderStyleTile(style: ReminderAnimationStyle) -> some View {
        let isSelected = settings.reminderStyle == style

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            settings.reminderStyle = style
        }) {
            VStack(spacing: Space.small) {
                reminderStyleMiniaturePreview(style: style)
                    .frame(height: Layout.sample)

                VStack(spacing: Space.tight) {
                    Text(style.title)
                        .font(isSelected ? TypeStyle.action : TypeStyle.body)
                        .foregroundStyle(isSelected ? appearance.primary : appearance.secondary)
                    Text(style.subtitle)
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.horizontal, Space.small)
            .padding(.vertical, Space.small)
            .frame(maxWidth: .infinity, minHeight: Layout.tile)
            .background(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .fill(isSelected ? appearance.settingsGroup : appearance.control)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .stroke(isSelected ? appearance.accent : Layout.white.opacity(Layout.wash), lineWidth: isSelected ? Layout.focus : appearance.lineWidth)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func reminderStyleMiniaturePreview(style: ReminderAnimationStyle) -> some View {
        switch style {
        case .glassPill:
            HStack(spacing: Space.tight) {
                Capsule(style: .continuous)
                    .fill(Layout.dusk)
                    .frame(width: Layout.innerDial, height: Layout.glyph)
                    .overlay(
                        HStack(spacing: Space.tight) {
                            Circle()
                                .fill(Layout.white.opacity(Layout.strong))
                                .frame(width: Layout.dot, height: Layout.dot)
                            Circle()
                                .fill(Layout.white.opacity(Layout.strong))
                                .frame(width: Layout.dot, height: Layout.dot)
                            RoundedRectangle(cornerRadius: Radius.small)
                                .fill(Layout.white.opacity(Layout.muted))
                                .frame(width: Layout.row, height: Layout.hair)
                        }
                    )
                    .overlay(Capsule(style: .continuous).stroke(Layout.white.opacity(Layout.tinted), lineWidth: appearance.lineWidth))

                Circle()
                    .fill(Layout.dusk)
                    .frame(width: Layout.badge, height: Layout.badge)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(TypeStyle.caption)
                            .foregroundStyle(Layout.white)
                    )
                    .overlay(Circle().stroke(Layout.white.opacity(Layout.shade), lineWidth: appearance.lineWidth))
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
                .fill(miniPalette.darkGlassOverlayColor)
                .frame(width: Layout.miniOrb, height: Layout.miniOrb)
                .overlay(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: miniPalette.orbGradientStops,
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            )
                        )
                        .frame(width: Layout.thumbnail, height: Layout.thumbnail)
                        .overlay(
                            MorphablePostureArrowShape(morphProgress: 1.0)
                                .stroke(miniPalette.iconInk, style: StrokeStyle(lineWidth: Layout.focus, lineCap: .round, lineJoin: .round))
                                .frame(width: Layout.orbCore, height: Layout.orbCore)
                        )
                )
                .overlay(Circle().stroke(Layout.white.opacity(Layout.shade), lineWidth: appearance.lineWidth))
                .shadow(color: Layout.black.opacity(Layout.shade), radius: Layout.orbBlur, y: Layout.orbLift)
        }
    }

    // MARK: - Popup Position Card & Helpers
    @ViewBuilder
    private var popupPositionCard: some View {
        settingsCard(title: "Popup Screen Position") {
            VStack(alignment: .leading, spacing: Space.regular) {
                // Vertical Position Slider
                VStack(alignment: .leading, spacing: Space.small) {
                    HStack {
                        Text("Vertical position")
                            .font(TypeStyle.body)
                        Spacer()
                        Text(String(format: "%.1f%% from top", settings.wellnessVerticalPosition * 100))
                            .font(TypeStyle.action)
                            .foregroundStyle(appearance.accent)
                    }

                    HStack(spacing: Space.small) {
                        Image(systemName: "arrow.up.to.line")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)

                        Slider(
                            value: $settings.wellnessVerticalPosition,
                            in: 0.02...0.90,
                            step: 0.0025,
                            onEditingChanged: { editing in
                                wellness.setPositionDragging(editing)
                            }
                        )
                        .accessibilityLabel("Vertical reminder position")

                        Image(systemName: "arrow.down.to.line")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                // Horizontal Position Slider
                VStack(alignment: .leading, spacing: Space.small) {
                    HStack {
                        Text("Horizontal position")
                            .font(TypeStyle.body)
                        Spacer()
                        Text(horizontalPositionDescription(pos: settings.wellnessHorizontalPosition))
                            .font(TypeStyle.action)
                            .foregroundStyle(appearance.accent)
                    }

                    HStack(spacing: Space.small) {
                        Image(systemName: "arrow.left.to.line")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)

                        Slider(
                            value: $settings.wellnessHorizontalPosition,
                            in: 0.05...0.95,
                            step: 0.01,
                            onEditingChanged: { editing in
                                wellness.setPositionDragging(editing)
                            }
                        )
                        .accessibilityLabel("Horizontal reminder position")

                        Image(systemName: "arrow.right.to.line")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                // Quick Actions: Preview Live and Reset to Default
                HStack(spacing: Space.small) {
                    Button(action: {
                        wellness.togglePreview()
                    }) {
                        HStack(spacing: Space.small) {
                            Image(systemName: wellness.isPreviewActive ? "stop.fill" : "play.fill")
                            Text(wellness.isPreviewActive ? "Hide Popup Preview" : "Preview Popup Position")
                        }
                        .font(TypeStyle.body)
                        .foregroundStyle(wellness.isPreviewActive ? appearance.danger : appearance.accent)
                        .padding(.horizontal, Space.small)
                        .padding(.vertical, Space.small)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.small)
                                .fill(wellness.isPreviewActive ? appearance.danger.opacity(Layout.wash) : appearance.accent.opacity(Layout.wash))
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button("Reset to Default (Top Right)") {
                        settings.wellnessVerticalPosition = 0.02
                        settings.wellnessHorizontalPosition = 0.95
                    }
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)
                    .buttonStyle(.plain)
                }
            }
        }
        .settingsSearchAnchor("wellness.popupPosition", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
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

    // MARK: - 4. Lock Screen Detail
    #if !IRIS_SANDBOX
    private var lockScreenDetail: some View {
        searchableScrollView(for: .lockScreen) {
            VStack(alignment: .leading, spacing: Space.large) {
                Text("Lock Screen Widget")
                    .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                // Interactive Live Preview matching Screenshot 6
                ZStack {
                    LinearGradient(
                        colors: [Layout.glass, Layout.darkGlass],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: Layout.banner)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.medium))

                    VStack(spacing: Space.small) {
                        Text("21:52")
                            .font(TypeStyle.display)
                            .foregroundStyle(Layout.white)

                        // Floating countdown widget
                        HStack(spacing: Space.small) {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(Layout.white)
                            Text("Coffee break • 14:40")
                                .font(TypeStyle.caption)
                                .foregroundStyle(Layout.white)
                        }
                        .padding(.horizontal, Space.regular)
                        .padding(.vertical, Space.small)
                        .background(Capsule().fill(Layout.white.opacity(Layout.tinted)))
                        .overlay(Capsule().stroke(Layout.white.opacity(Layout.shade), lineWidth: appearance.lineWidth))
                    }
                }

                settingsCard(title: "Lock Screen Options") {
                    Toggle("Show break status on the lock screen", isOn: $settings.lockScreenWidgetEnabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("lockScreen.widgetEnabled", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    Toggle("Liquid Glass effect", isOn: $settings.lockScreenLiquidGlass)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("lockScreen.liquidGlass", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    Toggle("Show over screen saver", isOn: $settings.lockScreenOverScreenSaver)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("lockScreen.overScreenSaver", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    HStack {
                        Text("Vertical offset")
                        Spacer()
                        Slider(value: $settings.lockScreenVerticalOffset, in: -100...100)
                        .accessibilityLabel("Lock screen vertical offset")
                            .frame(width: Layout.slider)
                    }
                    .settingsSearchAnchor("lockScreen.verticalOffset", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    VStack(alignment: .leading, spacing: Space.small) {
                        Button(action: {
                            LockScreenWidgetController.shared.togglePreview()
                        }) {
                            HStack(spacing: Space.small) {
                                Image(systemName: lockScreenWidget.isPreviewActive ? "stop.fill" : "play.fill")
                                Text(lockScreenWidget.isPreviewActive ? "Hide Lock Screen Pill Preview" : "Test Lock Screen Pill Now")
                            }
                            .font(TypeStyle.body)
                            .foregroundStyle(lockScreenWidget.isPreviewActive ? appearance.danger : appearance.primary)
                            .padding(.horizontal, Space.small)
                            .padding(.vertical, Space.small)
                            .background(
                                RoundedRectangle(cornerRadius: Radius.small)
                                    .fill(lockScreenWidget.isPreviewActive ? appearance.danger.opacity(Layout.wash) : Layout.white.opacity(Layout.faint))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Radius.small)
                                    .stroke(lockScreenWidget.isPreviewActive ? appearance.danger.opacity(Layout.shade) : Layout.white.opacity(Layout.wash), lineWidth: appearance.lineWidth)
                            )
                        }
                        .buttonStyle(.plain)

                        if lockScreenWidget.isPreviewActive {
                            Text("Preview is active on screen. Click the pill or the button above to hide (auto-closes in 6s).")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }
                    }
                    .padding(.top, Space.tight)
                    .settingsSearchAnchor("lockScreen.testPreview", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }
            }
            .padding(Space.large)
        }
    }

    #endif

    // MARK: - 5. Smart Pause Detail
    private var smartPauseDetail: some View {
        searchableScrollView(for: .smartPause) {
            VStack(alignment: .leading, spacing: Space.large) {
                Text("Smart Pause")
                    .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                settingsCard(title: "When to pause the timer") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        Toggle("During calls", isOn: $settings.pauseOnCameraMic)
                        Text("Pauses while the microphone is active or a supported calling app is in front.")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .settingsSearchAnchor("smartPause.cameraMic", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    Divider()

                    VStack(alignment: .leading, spacing: Space.small) {
                        Toggle("While presenting", isOn: $settings.pauseOnScreenShare)
                        Text("Pauses when a supported meeting or capture app is in front, even if you haven’t started sharing.")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .settingsSearchAnchor("smartPause.screenShare", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }

                #if !IRIS_SANDBOX
                settingsCard(title: "Media during breaks") {
                    Toggle("Pause supported players and resume afterward", isOn: $settings.pauseMediaOnBreak)
                        .settingsSearchAnchor("smartPause.pauseMedia", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    Toggle("Mute output if media is playing", isOn: $settings.autoMuteAudioOnBreak)
                        .settingsSearchAnchor("smartPause.autoMuteAudioOnBreak", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }
                #endif
            }
            .padding(Space.large)
        }
    }

    // MARK: - 6. Sounds Detail
    private var soundsDetail: some View {
        searchableScrollView(for: .sounds) {
            VStack(alignment: .leading, spacing: Space.large) {
                Text("Audio Effects & Trackpad Haptics")
                    .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                settingsCard(title: "Chime Settings") {
                    Toggle("Enable Sound Chimes", isOn: $settings.soundEnabled)

                    if settings.soundEnabled {
                        Divider()

                        VStack(alignment: .leading, spacing: Space.tight) {
                            Toggle("Auto-mute sound when video is playing", isOn: $settings.autoMuteSoundWhenVideoPlaying)
                            Text("Silences Iris's break chimes, tick sounds, and reminders whenever video or media is actively playing on screen (IINA, VLC, QuickTime, YouTube, Netflix).")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("sounds.autoMuteVideo", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        if settings.autoMuteSoundWhenVideoPlaying && videoDetector.isVideoPlaying {
                            HStack(spacing: Space.small) {
                                Circle()
                                    .fill(appearance.accent)
                                    .frame(width: Layout.indicator, height: Layout.indicator)
                                Text("Video playing on screen (\(videoDetector.activeVideoAppName ?? "Active")) — sound auto-muted")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.accent)
                            }
                            .padding(.top, Space.tight)
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: Space.small) {
                            Toggle("Play Sound When Break Starts", isOn: $settings.playStartSound)
                            Toggle("Play Sound When Break Ends", isOn: $settings.playEndSound)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("sounds.startEndChimes", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Toggle("Tactile tap & micro-win chimes", isOn: $settings.tactileSoundDelightsEnabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .settingsSearchAnchor("sounds.tactileDelights", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider()

                        HStack {
                            Text("Sound Theme")
                            Spacer()
                            Picker("Sound theme", selection: $settings.soundTheme) {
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
                            .frame(width: Layout.banner)
                        }
                        .settingsSearchAnchor("sounds.soundTheme", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        HStack {
                            Text("Volume")
                            Spacer()
                            Slider(value: $settings.soundVolume, in: 0.1...1.0)
                            .accessibilityLabel("Sound volume")
                                .frame(width: Layout.slider)
                        }
                        .settingsSearchAnchor("sounds.volume", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        HStack(spacing: Space.small) {
                            Text("Test:")
                                .font(TypeStyle.body)
                                .foregroundStyle(appearance.secondary)
                            Spacer()
                            Button {
                                AudioPlayerService.shared.playBreakStart(theme: settings.soundTheme, force: true)
                            } label: {
                                Label("Start", systemImage: "play.fill")
                            }
                            Button {
                                AudioPlayerService.shared.playBreakEnd(theme: settings.soundTheme, force: true)
                            } label: {
                                Label("End", systemImage: "play.fill")
                            }
                            Button {
                                AudioPlayerService.shared.playTick()
                            } label: {
                                Label("Tick", systemImage: "play.fill")
                            }
                        }
                    }
                }
                .settingsSearchAnchor("sounds.enableChimes", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

                settingsCard(title: "Force Touch Trackpad Haptics") {
                    Toggle("Enable Trackpad Haptics", isOn: $settings.trackpadHapticsEnabled)
                    Text("Provides physical tactile feedback on your Mac trackpad when breaks start, finish, countdown, and when interacting with controls.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)

                    if settings.trackpadHapticsEnabled {
                        Divider()

                        HStack(spacing: Space.small) {
                            Text("Test Haptics:")
                                .font(TypeStyle.body)
                                .foregroundStyle(appearance.secondary)
                            Spacer()
                            Button("Click Tap") { HapticFeedbackService.shared.buttonTap() }
                            Button("Heartbeat Pulse") { HapticFeedbackService.shared.breakCompleted() }
                            Button("Countdown Tick") { HapticFeedbackService.shared.countdownTick() }
                        }
                    }
                }
                .settingsSearchAnchor("sounds.trackpadHaptics", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.large)
        }
    }

    // MARK: - 7. Stats Detail
    private var statsDetail: some View {
        searchableScrollView(for: .stats) {
            VStack(alignment: .leading, spacing: Space.large) {
                VStack(alignment: .leading, spacing: Space.regular) {
                    Text("Activity history")
                        .font(TypeStyle.title)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Report", selection: $vm.selectedStatsSubTab) {
                        ForEach(StatsSubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }

                switch vm.selectedStatsSubTab {
                case .today:
                    todayStatsSection
                case .overall:
                    overallStatsSection
                case .monthly:
                    monthlyStatsSection
                }
            }
            .padding(Space.large)
        }
    }

    // MARK: - Today Stats Sub-Section
    private var todayStatsSection: some View {
        let todayMood = LivingIrisMood.from(stats: stats.todayStats)
        let goalInfo = IrisGoalPresentation.format(completed: stats.todayStats.breaksCompleted, goal: settings.dailyBreakGoal)
        let isDark = colorScheme == .dark

        return VStack(alignment: .leading, spacing: Space.large) {
            settingsCard(title: "Today’s screen score") {
                HStack(spacing: Space.large) {
                    LivingIrisGaugeView(
                        displayStats: stats.todayStats,
                        isDark: isDark,
                        openCount: 1,
                        isPanelOpen: vm.isWindowOpen,
                        breakCompletionToken: 0,
                        lastBreakCompletedAt: nil
                    ) {
                        withAnimation(appearance.motion(IrisDesign.Motion.reflow)) {
                            vm.showSettingsIrisKey.toggle()
                        }
                    }

                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            Image(systemName: todayMood.iconName)
                                .font(TypeStyle.action)
                                .foregroundStyle(appearance.reportInk(stats.todayStats.indexLevel))

                            Text(todayMood.title)
                                .font(TypeStyle.heading)
                                .foregroundStyle(appearance.reportInk(stats.todayStats.indexLevel))
                        }

                        Text(stats.todayStats.indexLevel.description)
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                            .lineSpacing(Space.tight)

                        HStack(spacing: Space.small) {
                            HStack(spacing: Space.tight) {
                                AnimatedStreakFlameView(
                                    streakDays: stats.currentStreakDays,
                                    isAnimating: vm.isWindowOpen,
                                    isDark: isDark
                                )
                                .scaleEffect(0.78)
                                .frame(width: Layout.icon, height: Layout.icon)

                                Text("\(stats.currentStreakDays)-Day Streak")
                                    .font(TypeStyle.caption)
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, Space.small)
                            .padding(.vertical, Space.tight)
                            .background(
                                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                                    .fill(appearance.warning.opacity(Layout.wash))
                            )

                            HStack(spacing: Space.tight) {
                                Image(systemName: goalInfo.isGoalHit ? "checkmark.seal.fill" : "target")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(goalInfo.isGoalHit ? appearance.accent : appearance.warning)
                                Text(goalInfo.primaryLabel)
                                    .font(TypeStyle.caption)
                                    .monospacedDigit()
                                Text(goalInfo.badgeLabel)
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(goalInfo.isGoalHit ? appearance.accent : appearance.warning)
                            }
                            .padding(.horizontal, Space.small)
                            .padding(.vertical, Space.tight)
                            .background(
                                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                                    .fill((goalInfo.isGoalHit ? appearance.accent : appearance.warning).opacity(Layout.wash))
                            )
                        }

                        if !stats.todayStats.hasEnoughScreenTime {
                            Text("Requires 15m screen time or 1 break to benchmark.")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.warning)
                        }
                    }
                }

                if vm.showSettingsIrisKey {
                    LivingIrisRingKeyView(
                        displayStats: stats.todayStats,
                        isDark: isDark,
                        primaryText: appearance.primary,
                        secondaryText: appearance.secondary
                    ) {
                        withAnimation(appearance.motion(IrisDesign.Motion.reflow)) {
                            vm.showSettingsIrisKey = false
                        }
                    }
                    .padding(.top, Space.small)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .settingsSearchAnchor("stats.todayScore", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

            settingsCard(title: "Today's Activity & Penalty Ledger") {
                Grid(alignment: .leading, horizontalSpacing: Space.large, verticalSpacing: Space.small) {
                    GridRow {
                        Text("Total Screen Time:").foregroundStyle(appearance.secondary)
                        Text(stats.todayStats.formattedWorkTime).bold()
                        Text("Continuous: \(Int(stats.todayStats.continuousWorkSeconds / 60))m (Max: \(Int(stats.todayStats.longestContinuousWorkSeconds / 60))m)").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Breaks Completed:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.breaksCompleted)").bold()
                        Text("+\(stats.todayStats.breaksCompleted * 3) pts recovery bonus").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                    GridRow {
                        Text("Breaks Snoozed:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.breaksSnoozed)").bold()
                        Text(stats.todayStats.breaksSnoozed > 1 ? "-\(max(0, stats.todayStats.breaksSnoozed - 1) * 2) pts (1 free)" : "0 pts (within 1 free snooze)").font(TypeStyle.caption).foregroundStyle(stats.todayStats.breaksSnoozed > 1 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("Advance Skips:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.advanceSkips)").bold()
                        Text(stats.todayStats.advanceSkips > 0 ? "-\(stats.todayStats.advanceSkips * 4) pts (-4 pts each)" : "0 pts").font(TypeStyle.caption).foregroundStyle(stats.todayStats.advanceSkips > 0 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("Prompt Skips:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.breaksSkipped)").bold()
                        Text(stats.todayStats.breaksSkipped > 0 ? "-\(stats.todayStats.breaksSkipped * 5) pts (-5 pts each)" : "0 pts").font(TypeStyle.caption).foregroundStyle(stats.todayStats.breaksSkipped > 0 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("Strain Overtime Intervals:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.overtimeIntervalsCount)").bold()
                        Text(stats.todayStats.overtimeIntervalsCount > 0 ? "-\(stats.todayStats.overtimeIntervalsCount * 2) pts (-2 pts per 15m)" : "0 pts").font(TypeStyle.caption).foregroundStyle(stats.todayStats.overtimeIntervalsCount > 0 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("Wellness Micro-habits:").foregroundStyle(appearance.secondary)
                        Text("\(stats.todayStats.wellnessCompleted)").bold()
                        Text("+\(stats.todayStats.wellnessCompleted) pts (+1 pt each)").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                HStack {
                    Text("Screen score")
                        .font(TypeStyle.action)
                    Spacer()
                    Text("\(stats.todayStats.eyeScore)% (\(stats.todayStats.indexLevel.title))")
                        .font(TypeStyle.action)
                        .foregroundStyle(appearance.reportInk(stats.todayStats.indexLevel))
                }
            }
            .settingsSearchAnchor("stats.todayLedger", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

            scoreCalculationRulesCard

            settingsCard(title: "Score & Data Management") {
                VStack(spacing: Space.small) {
                    HStack {
                        VStack(alignment: .leading, spacing: Space.tight) {
                            Text("Reset Today's Score")
                                .font(TypeStyle.body)
                            Text("Clears today’s screen time, breaks and habits.")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }

                        Spacer()

                        Button(action: {
                            MenuBarManager.shared.resetTodayStatsFromMenu()
                        }) {
                            Text("Reset Today")
                                .font(TypeStyle.body)
                        }
                    }
                    .settingsSearchAnchor("stats.resetToday", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: Space.tight) {
                            Text("Reset All Scores & History")
                                .font(TypeStyle.body)
                            Text("Permanently erases all historical daily stats, monthly reports, and all-time scores.")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }

                        Spacer()

                        Button(action: {
                            MenuBarManager.shared.resetAllStatsFromMenu()
                        }) {
                            Text("Reset All")
                                .font(TypeStyle.body)
                                .foregroundStyle(appearance.danger)
                        }
                    }
                    .settingsSearchAnchor("stats.resetAll", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }
            }
        }
    }

    // MARK: - Overall Stats Sub-Section
    private var overallStatsSection: some View {
        let report = stats.overallReport()

        return VStack(alignment: .leading, spacing: Space.large) {
            settingsCard(title: "Overall screen score") {
                HStack(spacing: Space.large) {
                    ZStack {
                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.outerStroke)
                            .frame(width: Layout.dial, height: Layout.dial)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.overallScore) / 100.0)
                            .stroke(Layout.purple, style: StrokeStyle(lineWidth: Layout.outerStroke, lineCap: .round))
                            .frame(width: Layout.dial, height: Layout.dial)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.middleStroke)
                            .frame(width: Layout.innerDial, height: Layout.innerDial)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.breakComplianceRatio))
                            .stroke(Layout.gold, style: StrokeStyle(lineWidth: Layout.middleStroke, lineCap: .round))
                            .frame(width: Layout.innerDial, height: Layout.innerDial)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.innerStroke)
                            .frame(width: Layout.orb, height: Layout.orb)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.wellnessRatio))
                            .stroke(Layout.emerald, style: StrokeStyle(lineWidth: Layout.innerStroke, lineCap: .round))
                            .frame(width: Layout.orb, height: Layout.orb)
                            .rotationEffect(.degrees(-90))

                        Text("\(report.overallScore)%")
                            .font(TypeStyle.heading)
                    }

                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            Image(systemName: report.overallIndexLevel.iconName)
                                .font(TypeStyle.action)
                                .foregroundStyle(appearance.reportInk(report.overallIndexLevel))

                            Text(report.overallIndexLevel.title)
                                .font(TypeStyle.heading)
                                .foregroundStyle(appearance.reportInk(report.overallIndexLevel))
                        }

                        Text("Your cumulative screen health score across all \(report.totalDaysTracked) tracked day\(report.totalDaysTracked == 1 ? "" : "s").")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                            .lineSpacing(Space.tight)

                        HStack(spacing: Space.small) {
                            Label("\(Int((report.breakComplianceRatio * 100).rounded()))% Compliance", systemImage: "checkmark.circle.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.accent)
                            Label("\(report.totalBreaksCompleted) Breaks Completed", systemImage: "cup.and.saucer.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        }
                        .padding(.top, Space.tight)
                    }
                }
            }
            .settingsSearchAnchor("stats.overallScore", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

            settingsCard(title: "All-Time Health & Activity Summary") {
                Grid(alignment: .leading, horizontalSpacing: Space.large, verticalSpacing: Space.small) {
                    GridRow {
                        Text("Total Days Tracked:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalDaysTracked) days").bold()
                        Text("Active screen time monitoring history").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Cumulative Screen Time:").foregroundStyle(appearance.secondary)
                        Text(report.formattedTotalWorkTime).bold()
                        Text("Daily Avg: \(report.averageDailyScreenTime)").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("All-Time Breaks Completed:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksCompleted)").bold()
                        Text("+\(report.totalBreaksCompleted * 3) pts total recovery bonus").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                    GridRow {
                        Text("All-Time Breaks Snoozed:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksSnoozed)").bold()
                        Text("\(report.totalBreaksSnoozed) total snooze delays").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("All-Time Skips (Prompt + Advance):").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksSkipped + report.totalAdvanceSkips)").bold()
                        Text("\(report.totalBreaksSkipped) prompt skips, \(report.totalAdvanceSkips) advance skips").font(TypeStyle.caption).foregroundStyle(report.totalBreaksSkipped + report.totalAdvanceSkips > 0 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("All-Time Wellness Micro-habits:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalWellnessCompleted)").bold()
                        Text("+\(report.totalWellnessCompleted) pts micro-habit wellness credits").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                HStack {
                    Text("Overall Net Health Score:")
                        .font(TypeStyle.action)
                    Spacer()
                    Text("\(report.overallScore)% (\(report.overallIndexLevel.title))")
                        .font(TypeStyle.action)
                        .foregroundStyle(appearance.reportInk(report.overallIndexLevel))
                }
            }
            .settingsSearchAnchor("stats.overallSummary", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

            scoreCalculationRulesCard

            settingsCard(title: "Score & Data Management") {
                HStack {
                    VStack(alignment: .leading, spacing: Space.tight) {
                        Text("Reset All Scores & History")
                            .font(TypeStyle.body)
                        Text("Permanently erases all historical daily stats, monthly reports, and all-time scores.")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)
                    }

                    Spacer()

                    Button(action: {
                        MenuBarManager.shared.resetAllStatsFromMenu()
                    }) {
                        Text("Reset All")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.danger)
                    }
                }
            }
        }
    }

    // MARK: - Monthly Stats Sub-Section
    private var monthlyStatsSection: some View {
        let report = stats.monthlyReport(for: vm.selectedReportMonthDate)

        return VStack(alignment: .leading, spacing: Space.large) {
            // Month Selector Header Card
            settingsCard(title: "Month Selection & Overview") {
                HStack(spacing: Space.small) {
                    Button(action: {
                        if let prevMonth = Calendar.current.date(byAdding: .month, value: -1, to: vm.selectedReportMonthDate) {
                            vm.selectedReportMonthDate = prevMonth
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(TypeStyle.action)
                    }
                    .accessibilityLabel("Previous month")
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
                        HStack(spacing: Space.small) {
                            Text(report.monthTitle)
                                .font(TypeStyle.action)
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
                            .font(TypeStyle.action)
                    }
                    .accessibilityLabel("Next month")
                    .buttonStyle(.plain)

                    Spacer()

                    Button("This Month") {
                        vm.selectedReportMonthDate = Date()
                    }
                    .font(TypeStyle.caption)
                    .buttonStyle(.link)
                }
            }
            .settingsSearchAnchor("stats.monthlyReport", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

            // Monthly Highlights Card
            settingsCard(title: "\(report.monthTitle) Performance") {
                HStack(spacing: Space.large) {
                    ZStack {
                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.outerStroke)
                            .frame(width: Layout.dial, height: Layout.dial)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageEyeScore) / 100.0)
                            .stroke(Layout.purple, style: StrokeStyle(lineWidth: Layout.outerStroke, lineCap: .round))
                            .frame(width: Layout.dial, height: Layout.dial)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.middleStroke)
                            .frame(width: Layout.innerDial, height: Layout.innerDial)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageBreakComplianceRatio))
                            .stroke(Layout.gold, style: StrokeStyle(lineWidth: Layout.middleStroke, lineCap: .round))
                            .frame(width: Layout.innerDial, height: Layout.innerDial)
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .stroke(appearance.secondary.opacity(Layout.wash), lineWidth: Layout.innerStroke)
                            .frame(width: Layout.orb, height: Layout.orb)

                        Circle()
                            .trim(from: 0, to: CGFloat(report.averageWellnessRatio))
                            .stroke(Layout.emerald, style: StrokeStyle(lineWidth: Layout.innerStroke, lineCap: .round))
                            .frame(width: Layout.orb, height: Layout.orb)
                            .rotationEffect(.degrees(-90))

                        Text("\(report.averageEyeScore)%")
                            .font(TypeStyle.heading)
                    }

                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            Image(systemName: report.overallIndexLevel.iconName)
                                .font(TypeStyle.action)
                                .foregroundStyle(appearance.reportInk(report.overallIndexLevel))

                            Text(report.overallIndexLevel.title)
                                .font(TypeStyle.heading)
                                .foregroundStyle(appearance.reportInk(report.overallIndexLevel))
                        }

                        Text("Monthly report for \(report.monthTitle). Tracked across \(report.activeDaysCount) active day\(report.activeDaysCount == 1 ? "" : "s") out of \(report.daysInMonth) days.")
                            .font(TypeStyle.body)
                            .foregroundStyle(appearance.secondary)
                            .lineSpacing(Space.tight)

                        HStack(spacing: Space.small) {
                            Label("\(report.formattedTotalWorkTime) Total Screen Time", systemImage: "clock.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                            Label("\(report.totalBreaksCompleted) Breaks Taken", systemImage: "cup.and.saucer.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.accent)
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
                Grid(alignment: .leading, horizontalSpacing: Space.large, verticalSpacing: Space.small) {
                    GridRow {
                        Text("Total Monthly Screen Time:").foregroundStyle(appearance.secondary)
                        Text(report.formattedTotalWorkTime).bold()
                        Text("Avg: \(report.formattedAvgDailyWorkTime)").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Total Breaks Completed:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksCompleted)").bold()
                        Text("+\(report.totalBreaksCompleted * 3) pts recovery credits").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                    GridRow {
                        Text("Total Breaks Snoozed:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksSnoozed)").bold()
                        Text("\(report.totalBreaksSnoozed) total snooze delays").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Total Skips (Prompt + Advance):").foregroundStyle(appearance.secondary)
                        Text("\(report.totalBreaksSkipped + report.totalAdvanceSkips)").bold()
                        Text("\(report.totalBreaksSkipped) prompt skips, \(report.totalAdvanceSkips) advance skips").font(TypeStyle.caption).foregroundStyle(report.totalBreaksSkipped + report.totalAdvanceSkips > 0 ? appearance.warning : appearance.secondary)
                    }
                    GridRow {
                        Text("Total Wellness Micro-habits:").foregroundStyle(appearance.secondary)
                        Text("\(report.totalWellnessCompleted)").bold()
                        Text("+\(report.totalWellnessCompleted) pts micro-habit wellness credits").font(TypeStyle.caption).foregroundStyle(appearance.accent)
                    }
                    GridRow {
                        Text("Average Break Compliance:").foregroundStyle(appearance.secondary)
                        Text("\(Int((report.averageBreakComplianceRatio * 100).rounded()))%").bold()
                        Text("\(report.activeDaysCount) of \(report.daysInMonth) days active").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                HStack {
                    Text("Monthly Average Screen Score:")
                        .font(TypeStyle.action)
                    Spacer()
                    Text("\(report.averageEyeScore)% (\(report.overallIndexLevel.title))")
                        .font(TypeStyle.action)
                        .foregroundStyle(appearance.reportInk(report.overallIndexLevel))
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
        let columns = Array(repeating: GridItem(.flexible(), spacing: Space.small), count: 7)
        let todayComps = calendar.dateComponents([.year, .month, .day], from: Date())

        return VStack(spacing: Space.small) {
            // Weekday Header Row
            HStack {
                ForEach(weekdaySymbols, id: \.self) { sym in
                    Text(sym)
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, Space.tight)

            LazyVGrid(columns: columns, spacing: Space.small) {
                // Empty leading cells before the 1st of the month
                ForEach(-leadingSpaces..<0, id: \.self) { _ in
                    IrisDesign.clear
                        .frame(height: Layout.day)
                }

                // Days 1 through daysInMonth
                ForEach(1...report.daysInMonth, id: \.self) { day in
                    let isToday = (todayComps.year == report.year && todayComps.month == report.month && todayComps.day == day)
                    let dayStat: DailyStats = (day - 1 < report.dailyStats.count) ? report.dailyStats[day - 1] : DailyStats(dateString: String(format: "%04d-%02d-%02d", report.year, report.month, day))
                    let isActive = (dayStat.workTimeSeconds > 0 || dayStat.totalBreaksScheduled > 0)

                    VStack(spacing: Space.tight) {
                        Text("\(day)")
                            .font(isToday ? TypeStyle.action : TypeStyle.caption)
                            .foregroundStyle(isToday ? appearance.accent : (isActive ? appearance.primary : appearance.secondary))

                        if isActive && dayStat.hasEnoughScreenTime {
                            Text("\(dayStat.eyeScore)%")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.reportInk(dayStat.indexLevel))
                                .padding(.horizontal, Space.tight)
                                .padding(.vertical, Space.tight)
                                .background(
                                    Capsule()
                                        .fill(appearance.reportInk(dayStat.indexLevel).opacity(Layout.faint))
                                )
                        } else if isActive {
                            Text("\(dayStat.breaksCompleted) brk")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.secondary)
                        } else {
                            Circle()
                                .fill(appearance.secondary.opacity(Layout.wash))
                                .frame(width: Layout.hair, height: Layout.hair)
                                .padding(.top, Space.tight)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: Layout.day)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.small)
                            .fill(appearance.secondary.opacity(isActive ? Layout.faint : Layout.quiet))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.small)
                            .stroke(isToday ? appearance.accent.opacity(Layout.strong) : IrisDesign.clear, lineWidth: appearance.lineWidth)
                    )
                    .contextMenu {
                        if isActive {
                            Button("Reset activity for \(dayStat.dateString)…") {
                                MenuBarManager.shared.resetDay(dayStat.dateString)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Popover Gauge Space Layout Card (Shown in General > Appearance, 2x2)
    private var statsGaugeSpaceLayoutCard: some View {
        let gridStyles: [StatsFlankStyle] = [.breakdown, .sparkline, .legend, .minimal]

        return settingsCard(icon: "rectangle.3.group", title: "Stats Popover Layout") {
            VStack(alignment: .leading, spacing: Space.small) {
                Text("Choose what appears beside Iris in Bloom in the Stats popover.")
                    .font(TypeStyle.caption)
                    .foregroundStyle(appearance.secondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Space.small) {
                    ForEach(gridStyles) { style in
                        flankStyleTile(for: style)
                    }
                }

                HStack(spacing: Space.small) {
                    Image(systemName: "info.circle")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.accent)
                    Text(settings.statsFlankStyle.description)
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                }
                .padding(.top, Space.tight)
            }
        }
        .settingsSearchAnchor("general.statsFlankLayout", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
    }

    private func flankStyleTile(for style: StatsFlankStyle) -> some View {
        let isSelected = settings.statsFlankStyle == style
        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            withAnimation(appearance.motion(IrisDesign.Motion.reflow)) {
                settings.statsFlankStyle = style
            }
        }) {
            HStack(spacing: Space.small) {
                ZStack {
                    Circle()
                        .fill(isSelected ? appearance.accent.opacity(Layout.tinted) : appearance.secondary.opacity(Layout.wash))
                        .frame(width: Layout.target, height: Layout.target)
                    Image(systemName: style.icon)
                        .font(TypeStyle.action)
                        .foregroundStyle(isSelected ? appearance.accent : appearance.secondary)
                }

                VStack(alignment: .leading, spacing: Space.tight) {
                    HStack(spacing: Space.tight) {
                        Text(style.title)
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.primary)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(TypeStyle.caption)
                                .foregroundStyle(appearance.accent)
                        }
                    }

                    Text(style.subtitle)
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Space.zero)
            }
            .padding(Space.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .fill(isSelected ? appearance.accent.opacity(Layout.faint) : appearance.secondary.opacity(Layout.faint))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .strokeBorder(isSelected ? appearance.accent.opacity(Layout.strong) : appearance.secondary.opacity(Layout.tinted), lineWidth: isSelected ? Layout.focus : appearance.lineWidth)
            )
            .contentShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Reusable Score Calculation Rules Card
    private var scoreCalculationRulesCard: some View {
        settingsCard(title: "Score Calculation & Penalty Rules") {
            VStack(alignment: .leading, spacing: Space.small) {
                Text("Screen Score starts with a 100-point benchmark. Penalties are deducted for missed breaks, repetitive snoozing, and prolonged screen strain. Recovery bonuses restore lost points up to 100% without banking credit against future skips.")
                    .font(TypeStyle.body)
                    .foregroundStyle(appearance.secondary)
                    .lineSpacing(Space.tight)

                Divider().padding(.vertical, Space.tight)

                Grid(alignment: .leading, horizontalSpacing: Space.large, verticalSpacing: Space.small) {
                    GridRow {
                        Text("Break Prompt Skip").font(TypeStyle.body)
                        Text("-5 pts per skip").font(TypeStyle.body).foregroundStyle(appearance.warning)
                        Text("Skipping when the break screen is active").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Advance Skip").font(TypeStyle.body)
                        Text("-4 pts per skip").font(TypeStyle.body).foregroundStyle(appearance.warning)
                        Text("Skipping upcoming break before it starts").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Repeated Snooze").font(TypeStyle.body)
                        Text("-2 pts per snooze").font(TypeStyle.body).foregroundStyle(appearance.warning)
                        Text("First daily snooze is free; subsequent snoozes penalized").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Continuous Screen Strain").font(TypeStyle.body)
                        Text("-2 pts per 15 min").font(TypeStyle.body).foregroundStyle(appearance.warning)
                        Text("Working continuously past 45m without resting").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Break Completed").font(TypeStyle.body)
                        Text("+3 pts bonus").font(TypeStyle.body).foregroundStyle(appearance.accent)
                        Text("Successfully completing scheduled short or long break").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    GridRow {
                        Text("Wellness Habit").font(TypeStyle.body)
                        Text("+1 pt bonus").font(TypeStyle.body).foregroundStyle(appearance.accent)
                        Text("Completing water, posture, or blink reminders").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                }

                Divider().padding(.vertical, Space.tight)

                HStack(spacing: Space.regular) {
                    HStack(spacing: Space.tight) {
                        Circle().fill(Layout.emerald).frame(width: Layout.keyDot, height: Layout.keyDot)
                        Text("Optimal: 90–100%").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    HStack(spacing: Space.tight) {
                        Circle().fill(Layout.sky).frame(width: Layout.keyDot, height: Layout.keyDot)
                        Text("Balanced: 75–89%").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    HStack(spacing: Space.tight) {
                        Circle().fill(Layout.gold).frame(width: Layout.keyDot, height: Layout.keyDot)
                        Text("Moderate: 60–74%").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                    HStack(spacing: Space.tight) {
                        Circle().fill(Layout.danger).frame(width: Layout.keyDot, height: Layout.keyDot)
                        Text("High Strain: 0–59%").font(TypeStyle.caption).foregroundStyle(appearance.secondary)
                    }
                }
            }
        }
        .settingsSearchAnchor("stats.scoringRules", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)
    }

    private func formatMonthTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: date)
    }

    // MARK: - 8. General Detail
    private var generalDetail: some View {
        searchableScrollView(for: .general) {
            VStack(alignment: .leading, spacing: Space.large) {
                Text("General")
                    .font(TypeStyle.title).accessibilityAddTraits(.isHeader)

                settingsCard(title: "Color Theme") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            ForEach(IrisColorTheme.allCases) { theme in
                                let isSelected = settings.colorTheme == theme
                                Button(action: {
                                    HapticFeedbackService.shared.buttonTap()
                                    AudioPlayerService.shared.playTactilePop()
                                    settings.colorTheme = theme
                                }) {
                                    VStack(alignment: .leading, spacing: Space.tight) {
                                        HStack(spacing: Space.tight) {
                                            Circle()
                                                .fill(theme.palette.primary)
                                                .frame(width: Layout.swatch, height: Layout.swatch)
                                                .overlay(Circle().stroke(Layout.white.opacity(Layout.muted), lineWidth: appearance.lineWidth))
                                            Circle()
                                                .fill(theme.palette.secondary)
                                                .frame(width: Layout.swatch, height: Layout.swatch)
                                                .overlay(Circle().stroke(Layout.white.opacity(Layout.muted), lineWidth: appearance.lineWidth))
                                            Spacer()
                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(TypeStyle.body)
                                                    .foregroundStyle(appearance.accent)
                                            }
                                        }
                                        Text(theme.shortTitle)
                                            .font(TypeStyle.caption)
                                            .foregroundStyle(appearance.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(Space.small)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                                            .fill(isSelected ? appearance.highlight : appearance.control)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                                            .stroke(isSelected ? appearance.accent : appearance.separator, lineWidth: isSelected ? Layout.focus : appearance.lineWidth)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("Your theme sets the accent color for controls and reminders.")
                            .font(TypeStyle.caption)
                            .foregroundStyle(appearance.secondary)
                    }
                }
                .settingsSearchAnchor("general.colorTheme", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion, isCard: true)

                statsGaugeSpaceLayoutCard

                settingsCard(title: "Streak protection") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        HStack(spacing: Space.small) {
                            ZStack {
                                RoundedRectangle(cornerRadius: Radius.small)
                                    .fill(appearance.info.opacity(Layout.tinted))
                                    .frame(width: Layout.thumbnail, height: Layout.thumbnail)
                                Image(systemName: "shield.lefthalf.filled")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.info)
                            }
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Rest Shields (Streak Protection): \(stats.restShieldsCount) / \(stats.maxRestShields)")
                                    .font(TypeStyle.action)
                                Text("Automatically protects your streak on busy crunch days; earn +1 every 5 completed days")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            Spacer()
                        }
                        .settingsSearchAnchor("general.restShields", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider().opacity(Layout.shade)

                        Toggle(isOn: $settings.isCrunchPauseEnabled) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Crunch / Weekend Pause Mode")
                                    .font(TypeStyle.body)
                                Text("Preserve your streak cleanly on scheduled off-days or heavy sprint weekends")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("general.crunchPause", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    }
                }

                settingsCard(title: "Menu Bar & Startup") {
                    VStack(alignment: .leading, spacing: Space.small) {
                        Toggle(isOn: Binding(
                            get: { !settings.showMenuBarTimer },
                            set: { settings.showMenuBarTimer = !$0 }
                        )) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Hide timer next to menu bar icon")
                                    .font(TypeStyle.body)
                                Text("Show only the Iris icon in your macOS menu bar (hover icon to peek at remaining time)")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("general.hideMenuBarTimer", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        Divider().opacity(Layout.shade)

                        Toggle(isOn: Binding(
                            get: { launchManager.isEnabled },
                            set: { launchManager.setStartAtLogin($0) }
                        )) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Start Iris at login")
                                    .font(TypeStyle.body)
                                Text("Automatically launch Iris when you log in to your Mac")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("general.startAtLogin", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                        if !launchManager.statusMessage.isEmpty {
                            HStack(spacing: Space.tight) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.accent)
                                Text(launchManager.statusMessage)
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                            .padding(.top, Space.tight)
                        }

                        Toggle(isOn: $settings.autoStartOnLaunch) {
                            VStack(alignment: .leading, spacing: Space.tight) {
                                Text("Automatically start counter on launch")
                                    .font(TypeStyle.body)
                                Text("Begin your configured timer when you open Iris")
                                    .font(TypeStyle.caption)
                                    .foregroundStyle(appearance.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSearchAnchor("general.autoStartOnLaunch", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                    }
                }

            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.large)
        }
    }

    // MARK: - 9. About Detail
    private var aboutDetail: some View {
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.2.0"
        return searchableScrollView(for: .about) {
            VStack(spacing: Space.regular) {
                Spacer(minLength: Space.small)

                VStack(spacing: Space.small) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [appearance.accent.opacity(Layout.shade), IrisDesign.clear],
                                    center: .center,
                                    startRadius: Layout.keyDot,
                                    endRadius: Layout.field
                                )
                            )
                            .frame(width: Layout.halo, height: Layout.halo)

                        if let appIcon = NSImage(named: NSImage.applicationIconName) {
                            Image(nsImage: appIcon)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: Layout.appIcon, height: Layout.appIcon)
                                .clipShape(RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
                                .shadow(color: Layout.black.opacity(Layout.shade), radius: Layout.iconBlur, y: Layout.iconLift)
                        } else {
                            Image(systemName: "eye.circle.fill")
                                .font(TypeStyle.display)
                                .foregroundStyle(appearance.accent)
                        }
                    }

                    Text("Iris")
                        .font(TypeStyle.title)

                    Text("Version \(appVersion)")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)

                    Text("Crafted for healthy screen habits and mindful eye wellness.")
                        .font(TypeStyle.body)
                        .foregroundStyle(appearance.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Space.roomy)

                    Text("Provides general screen wellness tips, not medical advice.")
                        .font(TypeStyle.caption)
                        .foregroundStyle(appearance.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Space.roomy)
                }

                #if !IRIS_SANDBOX
                VStack(spacing: Space.regular) {
                    Text("Iris is free and open source. You can support development with a coffee.")
                        .font(TypeStyle.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(appearance.secondary)
                    Button(action: IrisSupportLinks.openBuyMeACoffee) {
                        Label("Buy Me a Coffee", systemImage: "cup.and.saucer")
                    }
                    .settingsAction(appearance, prominent: true)
                }
                .padding(Space.regular)
                .frame(maxWidth: .infinity)
                .background(appearance.settingsGroup, in: Layout.group)
                .overlay(Layout.group.strokeBorder(appearance.groupEdge, lineWidth: appearance.lineWidth)
                    .allowsHitTesting(false))
                #endif

                HStack(spacing: Space.small) {
                    aboutCommunityLink(title: "Website", icon: "safari.fill") {
                        IrisSupportLinks.openWebsite()
                    }
                    aboutCommunityLink(title: "GitHub", icon: "chevron.left.forwardslash.chevron.right") {
                        IrisSupportLinks.openGitHub()
                    }
                    aboutCommunityLink(title: "Discussions", icon: "bubble.left.and.bubble.right.fill") {
                        MenuBarManager.shared.openDiscussions()
                    }
                    aboutCommunityLink(title: "Replay welcome tour", icon: "sparkles") {
                        MenuBarManager.shared.openOnboarding()
                    }
                    .settingsSearchAnchor("about.replayTour", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)
                }
                .foregroundStyle(appearance.primary)
                .settingsSearchAnchor("about.links", highlightedID: vm.highlightedAnchorID, theme: settings.colorTheme, reduceMotion: reduceMotion)

                Spacer(minLength: Space.small)
            }
            .frame(maxWidth: .infinity)
            .padding(Space.large)
        }
    }

    private func aboutCommunityLink(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Space.tight) {
                Image(systemName: icon)
                    .font(TypeStyle.caption)
                Text(title)
                    .font(TypeStyle.caption)
            }
        }
        .settingsAction(appearance)
    }
}

private struct SettingsActionStyle: ButtonStyle {
    let appearance: IrisDesign.Appearance
    let prominent: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let filled = prominent && enabled
        configuration.label
            .font(IrisDesign.Typography.action)
            .foregroundStyle(enabled ? (filled ? appearance.onAccent : appearance.primary) : appearance.unavailable)
            .padding(.horizontal, prominent ? IrisDesign.Space.regular : IrisDesign.Space.small)
            .padding(.vertical, IrisDesign.Space.small)
            .contentShape(Capsule())
            .modifier(IrisDesign.Glass(shape: IrisDesign.Radius.capsule,
                                       role: filled ? .prominent : .action, appearance: appearance))
            .overlay {
                if configuration.isPressed {
                    IrisDesign.Radius.capsule.fill(appearance.press).allowsHitTesting(false)
                }
            }
            .animation(appearance.motion(IrisDesign.Motion.press), value: configuration.isPressed)
    }
}

private extension View {
    func settingsAction(_ appearance: IrisDesign.Appearance, prominent: Bool = false) -> some View {
        buttonStyle(SettingsActionStyle(appearance: appearance, prominent: prominent))
    }

    func settingsSearchAnchor(
        _ id: String,
        highlightedID: String?,
        theme: IrisColorTheme,
        reduceMotion: Bool,
        isCard: Bool = false
    ) -> some View {
        let isHighlighted = (highlightedID == id)
        let cornerRadius = isCard ? IrisDesign.Radius.large : IrisDesign.Radius.small
        let inset = IrisDesign.Space.tight
        let accent = theme.palette.primary

        return self
            .id(id)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isHighlighted ? accent.opacity(IrisDesign.Settings.wash) : IrisDesign.clear)
                    .padding(-inset)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isHighlighted ? accent.opacity(IrisDesign.Settings.strong) : IrisDesign.clear, lineWidth: isHighlighted ? IrisDesign.Settings.focus : IrisDesign.Space.zero)
                    .padding(-inset)
                    .allowsHitTesting(false)
            )
            .animation(reduceMotion ? nil : IrisDesign.Motion.transition, value: isHighlighted)
    }
}

// MARK: - Inline 3-Ring Key Overlay (Triggered by Tapping the Living Iris)
public struct LivingIrisRingKeyView: View {
    private typealias Space = IrisDesign.Space
    private typealias TypeStyle = IrisDesign.Typography
    @Environment(\.colorSchemeContrast) private var contrast
    private var appearance: IrisDesign.Appearance {
        .init(dark: isDark, theme: .biophilicSage, increasedContrast: contrast == .increased,
              reduceTransparency: true, reduceMotion: true)
    }

    let displayStats: DailyStats
    let isDark: Bool
    let primaryText: Color
    let secondaryText: Color
    let onDismiss: () -> Void

    public init(
        displayStats: DailyStats,
        isDark: Bool,
        primaryText: Color,
        secondaryText: Color,
        onDismiss: @escaping () -> Void
    ) {
        self.displayStats = displayStats
        self.isDark = isDark
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let compliancePct = Int((displayStats.breakComplianceRatio * 100.0).rounded())
        let habitsCount = min(8, displayStats.wellnessCompleted)

        VStack(alignment: .leading, spacing: Space.small) {
            HStack {
                HStack(spacing: Space.small) {
                    Image(systemName: "eye.circle.fill")
                        .font(TypeStyle.action)
                        .foregroundStyle(appearance.habitMarker)
                    Text("Inside the Living Iris")
                        .font(TypeStyle.action)
                        .foregroundStyle(primaryText)
                }

                Spacer()

                Button(action: {
                    HapticFeedbackService.shared.buttonTap()
                    onDismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(TypeStyle.action)
                        .foregroundStyle(secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close iris ring guide")
            }

            VStack(spacing: Space.small) {
                ringLegendRow(
                    shapeSymbol: "circle.fill",
                    ringOrder: "Outer Ring",
                    title: "Screen Score",
                    value: displayStats.hasEnoughScreenTime ? "\(displayStats.eyeScore)%" : "--",
                    detail: "100 pt daily baseline minus skips & overtime",
                    color: appearance.scoreMarker
                )
                ringLegendRow(
                    shapeSymbol: "triangle.fill",
                    ringOrder: "Middle Ring",
                    title: "Break Compliance",
                    value: displayStats.totalBreaksScheduled > 0 ? "\(compliancePct)%" : "--",
                    detail: displayStats.totalBreaksScheduled > 0
                        ? "\(displayStats.breaksCompleted) of \(displayStats.totalBreaksScheduled) breaks taken"
                        : "No breaks recorded yet",
                    color: appearance.breakMarker
                )
                ringLegendRow(
                    shapeSymbol: "diamond.fill",
                    ringOrder: "Inner Ring",
                    title: "Micro-Habits",
                    value: "\(habitsCount)/8",
                    detail: "+1 pt recovery per 2-second habit",
                    color: appearance.habitMarker
                )
            }

            Text("Scoring: +3 pts break completed • 1st snooze free (-2 pts after) • -4/-5 pts skip")
                .font(TypeStyle.caption)
                .foregroundStyle(secondaryText)
                .padding(.top, Space.tight)
        }
        .padding(Space.small)
        .background(appearance.settingsCanvas, in: IrisDesign.Settings.group)
        .overlay(IrisDesign.Settings.group.strokeBorder(appearance.groupEdge, lineWidth: appearance.lineWidth)
            .allowsHitTesting(false))
    }

    private func ringLegendRow(
        shapeSymbol: String,
        ringOrder: String,
        title: String,
        value: String,
        detail: String,
        color: Color
    ) -> some View {
        HStack(spacing: Space.small) {
            Image(systemName: shapeSymbol)
                .font(TypeStyle.caption)
                .foregroundStyle(appearance.increasedContrast ? primaryText : color)
                .frame(width: Space.regular)

            VStack(alignment: .leading, spacing: Space.tight) {
                HStack(spacing: Space.tight) {
                    Text(title)
                        .font(TypeStyle.action)
                        .foregroundStyle(primaryText)
                    Text("(\(ringOrder))")
                        .font(TypeStyle.caption)
                        .foregroundStyle(secondaryText)
                }
                Text(detail)
                    .font(TypeStyle.caption)
                    .foregroundStyle(secondaryText)
            }

            Spacer()

            Text(value)
                .font(TypeStyle.action)
                .monospacedDigit()
                .foregroundStyle(appearance.increasedContrast ? primaryText : color)
        }
        .padding(Space.small)
        .background(
            RoundedRectangle(cornerRadius: IrisDesign.Radius.small, style: .continuous)
                .fill(appearance.settingsGroup)
        )
        .accessibilityElement(children: .combine)
    }
}
