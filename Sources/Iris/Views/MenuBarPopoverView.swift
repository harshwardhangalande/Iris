import SwiftUI
import AppKit

final class PopoverViewModel: ObservableObject {
    @Published var selectedTab: String = "Now" // "Now" or "Stats"
    @Published var selectedDateOffset: Int = 0  // 0 = today, -1 = yesterday
}

public struct MenuBarPopoverView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var stats = StatsManager.shared
    @StateObject private var vm = PopoverViewModel()

    public init() {}

    private var formattedRemainingTime: String {
        let seconds = Int(timerManager.timeRemaining)
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Navigation Bar
            topBar
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

            Divider()
                .background(Color.white.opacity(0.12))

            // Tab Content
            Group {
                if vm.selectedTab == "Now" {
                    nowTabView
                } else {
                    statsTabView
                }
            }
            .frame(width: 320, height: 260)
        }
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
        )
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Navigation Bar
    private var topBar: some View {
        HStack {
            // Left icon (Calendar shown when on Stats tab, matches Screenshot 2)
            if vm.selectedTab == "Stats" {
                Button(action: {
                    // Reset to today
                    vm.selectedDateOffset = 0
                }) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
                .frame(width: 28, alignment: .leading)
            } else {
                Spacer()
                    .frame(width: 28)
            }

            Spacer()

            // Center: Segmented Control [ Now | Stats ]
            HStack(spacing: 2) {
                tabButton(title: "Now", isSelected: vm.selectedTab == "Now") {
                    vm.selectedTab = "Now"
                }

                tabButton(title: "Stats", isSelected: vm.selectedTab == "Stats") {
                    vm.selectedTab = "Stats"
                }
            }
            .padding(2)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.12))
            )

            Spacer()

            // Right: Settings Gear Icon (Screenshot 3)
            Button(action: {
                openGearMenu()
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(.white.opacity(0.85))
            }
            .buttonStyle(.plain)
            .frame(width: 28, alignment: .trailing)
        }
    }

    private func tabButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(isSelected ? .white : .white.opacity(0.6))
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.white.opacity(0.24) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Now Tab (Screenshot 1)
    private var nowTabView: some View {
        VStack(spacing: 20) {
            Spacer()

            if !timerManager.isWorkModeActive {
                // Stopped State (Matches Screenshot 1)
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.4), lineWidth: 2)
                        .frame(width: 24, height: 24)

                    Circle()
                        .fill(Color.white.opacity(0.7))
                        .frame(width: 6, height: 6)
                }

                Text("Start Iris to enable screen breaks and\nwellness reminders")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 20)

                Button(action: {
                    timerManager.startWorkMode()
                }) {
                    Text("Start Iris")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.92))
                        )
                }
                .buttonStyle(.plain)

            } else {
                // Running Active State
                VStack(spacing: 6) {
                    Text(formattedRemainingTime)
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)

                    Text("Until next \(timerManager.nextBreakType.title) (\(timerManager.nextBreakType == .shortBreak ? "20s" : "5m"))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }

                HStack(spacing: 12) {
                    Button(action: {
                        timerManager.triggerBreak(type: timerManager.nextBreakType)
                    }) {
                        Text("Take Break Now")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.white.opacity(0.92)))
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        timerManager.snoozeBreak(seconds: 300)
                    }) {
                        Text("Snooze 5m")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.white.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: {
                    timerManager.stopWorkMode()
                }) {
                    Text("Stop Iris")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Stats Tab (Screenshots 2 & 4)
    private var statsTabView: some View {
        VStack(spacing: 14) {
            // Date Switcher: < Today's Screen Score > (Screenshot 4)
            HStack(spacing: 8) {
                Button(action: { vm.selectedDateOffset -= 1 }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.6))
                }
                .buttonStyle(.plain)

                Text(vm.selectedDateOffset == 0 ? "Today's Screen Score" : "Yesterday's Screen Score")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))

                Button(action: {
                    if vm.selectedDateOffset < 0 { vm.selectedDateOffset += 1 }
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(vm.selectedDateOffset < 0 ? .white.opacity(0.6) : .white.opacity(0.2))
                }
                .buttonStyle(.plain)
                .disabled(vm.selectedDateOffset >= 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
            )
            .padding(.top, 8)

            // Iris Rainbow Gauge with Relaxed Eyes (Screenshots 2 & 4)
            ZStack {
                // Outer Violet Arc
                Circle()
                    .trim(from: 0.5, to: 1.0)
                    .stroke(
                        Color(red: 0.6, green: 0.35, blue: 0.9),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .frame(width: 90, height: 90)
                    .rotationEffect(.degrees(0))

                // Middle Amber Arc
                Circle()
                    .trim(from: 0.5, to: 1.0)
                    .stroke(
                        Color(red: 0.98, green: 0.72, blue: 0.2),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .frame(width: 78, height: 78)
                    .rotationEffect(.degrees(0))

                // Inner Teal Arc
                Circle()
                    .trim(from: 0.5, to: 1.0)
                    .stroke(
                        Color(red: 0.1, green: 0.85, blue: 0.8),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .frame(width: 66, height: 66)
                    .rotationEffect(.degrees(0))

                // Relaxed Eyes in center "--  --"
                HStack(spacing: 8) {
                    Capsule()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 10, height: 3)

                    Capsule()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 10, height: 3)
                }
                .offset(y: -4)
            }
            .frame(height: 50)

            if !timerManager.isWorkModeActive {
                // Today's stats are frozen card (Screenshot 2)
                VStack(spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "snowflake")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.8))

                        Text("Today's stats are frozen")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                    }

                    Text("Iris is currently stopped, so no activity is being tracked. Start Iris to resume recording.")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 4)

                    Button(action: {
                        timerManager.startWorkMode()
                        vm.selectedTab = "Now"
                    }) {
                        Text("Start Iris")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.black)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.white.opacity(0.92)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 8)
            } else {
                // Active Stats Display
                VStack(spacing: 6) {
                    HStack(spacing: 24) {
                        VStack(spacing: 2) {
                            Text("\(stats.todayStats.breaksCompleted)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Taken")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }

                        VStack(spacing: 2) {
                            Text("\(stats.todayStats.breaksSnoozed)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Snoozed")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }

                        VStack(spacing: 2) {
                            Text("\(Int(stats.todayStats.workTimeSeconds / 60))m")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Work Time")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .padding(.top, 4)

                    Text("Eye Health Score: \(stats.todayStats.eyeScore)%")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.teal)
                        .padding(.top, 4)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Gear Context Menu (Screenshot 3)
    private func openGearMenu() {
        let menu = NSMenu()

        // 1. Start / Stop Iris (⇧⌘R)
        let toggleTitle = timerManager.isWorkModeActive ? "Stop Iris" : "Start Iris"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(MenuBarManager.shared.toggleWorkModeFromMenu), keyEquivalent: "R")
        toggleItem.keyEquivalentModifierMask = [.command, .shift]
        toggleItem.target = MenuBarManager.shared
        menu.addItem(toggleItem)

        menu.addItem(NSMenuItem.separator())

        // 2. Links
        let roadmapItem = NSMenuItem(title: "Roadmap and Feedback", action: #selector(MenuBarManager.shared.openRoadmap), keyEquivalent: "")
        roadmapItem.target = MenuBarManager.shared
        menu.addItem(roadmapItem)

        let docsItem = NSMenuItem(title: "Documentation", action: #selector(MenuBarManager.shared.openDocs), keyEquivalent: "")
        docsItem.target = MenuBarManager.shared
        menu.addItem(docsItem)

        let discordItem = NSMenuItem(title: "Join Discord", action: #selector(MenuBarManager.shared.openDiscord), keyEquivalent: "")
        discordItem.target = MenuBarManager.shared
        menu.addItem(discordItem)

        menu.addItem(NSMenuItem.separator())

        // 3. Pro / License status
        let licenseItem = NSMenuItem(title: "Iris", action: nil, keyEquivalent: "")
        licenseItem.isEnabled = false
        menu.addItem(licenseItem)

        menu.addItem(NSMenuItem.separator())

        // 4. Version info
        let versionItem = NSMenuItem(title: "Version 2.5.0", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        let aboutItem = NSMenuItem(title: "About...", action: #selector(MenuBarManager.shared.openAbout), keyEquivalent: "")
        aboutItem.target = MenuBarManager.shared
        menu.addItem(aboutItem)

        let updateItem = NSMenuItem(title: "Check for updates...", action: #selector(MenuBarManager.shared.checkForUpdates), keyEquivalent: "")
        updateItem.target = MenuBarManager.shared
        menu.addItem(updateItem)

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(MenuBarManager.shared.openSettings), keyEquivalent: ",")
        settingsItem.target = MenuBarManager.shared
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        // 5. Quit
        let quitItem = NSMenuItem(title: "Quit", action: #selector(MenuBarManager.shared.quitApp), keyEquivalent: "q")
        quitItem.target = MenuBarManager.shared
        menu.addItem(quitItem)

        // Pop up the menu right under the mouse
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}
