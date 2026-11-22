import SwiftUI
import AppKit

public final class PopoverViewModel: ObservableObject {
    public static let shared = PopoverViewModel()

    @Published public var selectedTab: String = "Now" // "Now" or "Stats"
    @Published public var selectedDateOffset: Int = 0  // 0 = today, -1 = yesterday
    @Published public var appearanceScale: CGFloat = 1.0
    @Published public var appearanceOpacity: Double = 1.0

    public init() {}

    public func triggerOpenAnimation() {
        // Appears directly in place at 96% scale anchored to the top menu bar, then gives a crisp spring expand to 100%
        appearanceScale = 0.96
        appearanceOpacity = 1.0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
                self?.appearanceScale = 1.0
            }
        }
    }
}

// Native macOS Hardware Visual Effect Blur
public struct VisualEffectBlur: NSViewRepresentable {
    public var material: NSVisualEffectView.Material = .menu
    public var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    public var state: NSVisualEffectView.State = .active

    public init(
        material: NSVisualEffectView.Material = .menu,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.wantsLayer = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

// Mathematically bounded semicircle arc shape that never overflows its bounding frame
struct RainbowArc: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        return p
    }
}

public struct MenuBarPopoverView: View {
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var vm: PopoverViewModel

    @Environment(\.colorScheme) var colorScheme

    public init(vm: PopoverViewModel = .shared) {
        self.vm = vm
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    private var primaryText: Color {
        isDark ? .white : .black
    }

    private var secondaryText: Color {
        isDark ? Color.white.opacity(0.65) : Color.black.opacity(0.6)
    }

    private var mutedText: Color {
        isDark ? Color.white.opacity(0.5) : Color.black.opacity(0.45)
    }

    private var iconTint: Color {
        isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.75)
    }

    private var dividerColor: Color {
        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.1)
    }

    private var primaryButtonBg: Color {
        isDark ? Color.white.opacity(0.92) : Color.black.opacity(0.9)
    }

    private var primaryButtonFg: Color {
        isDark ? .black : .white
    }

    private var formattedRemainingTime: String {
        let seconds = Int(timerManager.timeRemaining)
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    public var body: some View {
        ZStack {
            // 1. Native macOS hardware glass blur (reveals wallpaper text clearly like Antigravity menu)
            VisualEffectBlur(material: .menu, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            // 2. Almost transparent liquid glass tint (crystal-clear, lets desktop show through)
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.04) : Color.white.opacity(0.12))

            // 3. Ethereal, faint emerald accent at bottom edge (whisper-thin glow)
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.15, green: 0.95, blue: 0.65, opacity: 0.09),
                            Color(red: 0.10, green: 0.80, blue: 0.55, opacity: 0.03),
                            Color.clear
                        ]),
                        center: .bottomTrailing,
                        startRadius: 10,
                        endRadius: 180
                    )
                )

            // 4. Specular Top Edge Glare
            VStack {
                LinearGradient(
                    colors: [
                        Color.white.opacity(isDark ? 0.18 : 0.35),
                        Color.white.opacity(0.02),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 38)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            // 5. Delicate translucent border (like Antigravity menu in Image 2)
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.32),
                            Color.white.opacity(0.12),
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.18)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )

            // 6. Card Content
            VStack(spacing: 0) {
                // Top Navigation Bar
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 12)

                Divider()
                    .background(dividerColor)

                // Tab Content
                Group {
                    if vm.selectedTab == "Now" {
                        nowTabView
                    } else {
                        statsTabView
                    }
                }
                .frame(width: 330, height: 260)
            }
        }
        .frame(width: 330, height: 320)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .scaleEffect(vm.appearanceScale, anchor: .top)
        .opacity(vm.appearanceOpacity)
    }

    // MARK: - Top Navigation Bar
    private var topBar: some View {
        HStack {
            // Left icon (Calendar shown when on Stats tab, matches Screenshot 2)
            if vm.selectedTab == "Stats" {
                Button(action: {
                    vm.selectedDateOffset = 0
                }) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(iconTint)
                }
                .buttonStyle(.plain)
                .frame(width: 28, alignment: .leading)
            } else {
                Spacer()
                    .frame(width: 28)
            }

            Spacer()

            // Center: Segmented Control [ Now | Stats ] using Liquid Glass
            HStack(spacing: 2) {
                tabButton(title: "Now", isSelected: vm.selectedTab == "Now") {
                    vm.selectedTab = "Now"
                }

                tabButton(title: "Stats", isSelected: vm.selectedTab == "Stats") {
                    vm.selectedTab = "Stats"
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
            )

            Spacer()

            // Right: Settings Gear Icon (Screenshot 3)
            Button(action: {
                openGearMenu()
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(iconTint)
            }
            .buttonStyle(.plain)
            .frame(width: 28, alignment: .trailing)
        }
    }

    private func tabButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(isSelected ? primaryText : secondaryText)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(isSelected ? (isDark ? Color.white.opacity(0.24) : Color.black.opacity(0.12)) : Color.clear)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.white.opacity(0.2) : Color.clear, lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
        .satisfyingPopOnHover()
    }

    // MARK: - Now Tab (Screenshot 1)
    private var nowTabView: some View {
        VStack(spacing: 20) {
            Spacer()

            if !timerManager.isWorkModeActive {
                // Stopped State (Matches Screenshot 1)
                ZStack {
                    Circle()
                        .stroke(isDark ? Color.white.opacity(0.4) : Color.black.opacity(0.35), lineWidth: 2)
                        .frame(width: 24, height: 24)

                    Circle()
                        .fill(isDark ? Color.white.opacity(0.7) : Color.black.opacity(0.65))
                        .frame(width: 6, height: 6)
                }

                Text("Start Iris to enable screen breaks and\nwellness reminders")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 20)

                Button(action: {
                    timerManager.startWorkMode()
                }) {
                    Text("Start Iris")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(primaryButtonFg)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(primaryButtonBg)
                        )
                }
                .buttonStyle(.plain)
                .satisfyingPopOnHover()

            } else {
                // Running Active State
                VStack(spacing: 6) {
                    Text(formattedRemainingTime)
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .foregroundColor(primaryText)

                    Text("Until next \(timerManager.nextBreakType.title) (\(timerManager.nextBreakType == .shortBreak ? "20s" : "5m"))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(secondaryText)
                }

                HStack(spacing: 12) {
                    Button(action: {
                        timerManager.triggerBreak(type: timerManager.nextBreakType)
                    }) {
                        Text("Take Break Now")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryButtonFg)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(primaryButtonBg))
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        timerManager.snoozeBreak(seconds: 300)
                    }) {
                        Text("Snooze 5m")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(primaryText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button(action: {
                    timerManager.stopWorkMode()
                }) {
                    Text("Stop Iris")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(mutedText)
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
        VStack(spacing: 12) {
            // Date Switcher: < Today's Screen Score > (Screenshot 4)
            HStack(spacing: 8) {
                Button(action: { vm.selectedDateOffset -= 1 }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(secondaryText)
                }
                .buttonStyle(.plain)

                Text(vm.selectedDateOffset == 0 ? "Today's Screen Score" : "Yesterday's Screen Score")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(primaryText.opacity(0.9))

                Button(action: {
                    if vm.selectedDateOffset < 0 { vm.selectedDateOffset += 1 }
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(vm.selectedDateOffset < 0 ? secondaryText : mutedText.opacity(0.4))
                }
                .buttonStyle(.plain)
                .disabled(vm.selectedDateOffset >= 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
            )
            .padding(.top, 10)

            // Iris Rainbow Gauge with Relaxed Eyes (Screenshots 2 & 4) - Mathematically bounded, never overlaps
            ZStack(alignment: .bottom) {
                // Outer Violet Arc
                RainbowArc(radius: 40)
                    .stroke(
                        Color(red: 0.60, green: 0.35, blue: 0.90),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )

                // Middle Amber Arc
                RainbowArc(radius: 32)
                    .stroke(
                        Color(red: 0.98, green: 0.72, blue: 0.20),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )

                // Inner Teal Arc
                RainbowArc(radius: 24)
                    .stroke(
                        Color(red: 0.10, green: 0.85, blue: 0.80),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )

                // Relaxed Eyes in center "--  --"
                HStack(spacing: 8) {
                    Capsule()
                        .fill(isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.75))
                        .frame(width: 9, height: 3)

                    Capsule()
                        .fill(isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.75))
                        .frame(width: 9, height: 3)
                }
                .padding(.bottom, 6)
            }
            .frame(width: 90, height: 44)
            .padding(.vertical, 2)

            if !timerManager.isWorkModeActive {
                // Today's stats are frozen card (Screenshot 2)
                VStack(spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "snowflake")
                            .font(.system(size: 13))
                            .foregroundColor(iconTint)

                        Text("Today's stats are frozen")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(primaryText)
                    }

                    Text("Iris is currently stopped, so no activity is being tracked. Start Iris to resume recording.")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(secondaryText)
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
                            .foregroundColor(primaryButtonFg)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(primaryButtonBg))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 8)
            } else {
                // Active Stats Display for selected day (today or yesterday)
                let currentDisplayStats = stats.stats(for: vm.selectedDateOffset)
                VStack(spacing: 6) {
                    HStack(spacing: 24) {
                        VStack(spacing: 2) {
                            Text("\(currentDisplayStats.breaksCompleted)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(primaryText)
                            Text("Taken")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(mutedText)
                        }

                        VStack(spacing: 2) {
                            Text("\(currentDisplayStats.breaksSnoozed)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(primaryText)
                            Text("Snoozed")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(mutedText)
                        }

                        VStack(spacing: 2) {
                            Text("\(Int(currentDisplayStats.workTimeSeconds / 60))m")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(primaryText)
                            Text("Work Time")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(mutedText)
                        }
                    }
                    .padding(.top, 4)

                    Text("Eye Health Score: \(currentDisplayStats.eyeScore)%")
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
        let versionItem = NSMenuItem(title: "Version 1.0.0", action: nil, keyEquivalent: "")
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

        if let window = NSApp.keyWindow, let contentView = window.contentView {
            let locationInWindow = window.mouseLocationOutsideOfEventStream
            menu.popUp(positioning: nil, at: locationInWindow, in: contentView)
        } else {
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
    }
}
