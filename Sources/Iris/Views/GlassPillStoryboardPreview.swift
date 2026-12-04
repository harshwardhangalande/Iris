import SwiftUI

#if DEBUG

// MARK: - Storyboard Backdrop Canvas with Optional Localized Lower-Left Wake (Preview-Only)

struct GlassPillStoryboardBackdrop: View {
    let wakeProgress: CGFloat
    let wakeOriginXOffset: CGFloat
    let pillHeight: CGFloat
    let preset: OrbColorPreset
    let colorScheme: ColorScheme

    var body: some View {
        ZStack {
            if preset == .reference || colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(.sRGB, red: 0.149, green: 0.141, blue: 0.220, opacity: 1.0),
                        Color(.sRGB, red: 0.176, green: 0.169, blue: 0.255, opacity: 1.0), // #2D2B41
                        Color(.sRGB, red: 0.125, green: 0.118, blue: 0.192, opacity: 1.0)
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(.sRGB, red: 0.87, green: 0.90, blue: 0.95, opacity: 1.0),
                        Color(.sRGB, red: 0.93, green: 0.95, blue: 0.98, opacity: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            // Diagonal glass bands for studio backdrop preview, with subtle wake bend near lower-left
            Canvas { ctx, size in
                let bandColor = (preset == .reference || colorScheme == .dark)
                    ? Color(.sRGB, red: 0.45, green: 0.44, blue: 0.65, opacity: 0.42)
                    : Color(.sRGB, red: 0.25, green: 0.34, blue: 0.55, opacity: 0.16)

                for lineIndex in 0..<2 {
                    let yStart = size.height * (0.48 + CGFloat(lineIndex) * 0.34)
                    let yEnd = size.height * (0.04 + CGFloat(lineIndex) * 0.34)

                    var path = Path()
                    let steps = 48
                    for i in 0...steps {
                        let frac = CGFloat(i) / CGFloat(steps)
                        let x = frac * size.width
                        var y = yStart + (yEnd - yStart) * frac

                        if wakeProgress > 0.01 && wakeProgress < 0.98 {
                            let wakeCenterX = (size.width * 0.5) + wakeOriginXOffset
                            let dist = abs(x - wakeCenterX)
                            let envelope = exp(-pow(dist / max(24, pillHeight * 0.9), 2))
                            let ring = sin(wakeProgress * .pi)
                            y += envelope * ring * 6.5 * sin((x - wakeCenterX) * 0.18 - wakeProgress * 6.0)
                        }

                        if i == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }

                    ctx.stroke(path, with: .color(bandColor), lineWidth: 2.0)
                }
            }
        }
    }
}

// MARK: - Interactive Time Scrubber Preview Canvas

private final class GlassPillPreviewScrubberModel: ObservableObject {
    @Published var scrubberTime: TimeInterval = 0.12
    @Published var preset: OrbColorPreset = .reference
    @Published var colorScheme: ColorScheme = .dark
    @Published var reduceMotion: Bool = false
    @Published var reduceTransparency: Bool = false
    @Published var useReferenceTiming: Bool = true
    @Published var isPlaying: Bool = false

    private var playTimer: Timer?

    deinit {
        stop()
    }

    func togglePlayback(maxTime: TimeInterval) {
        if isPlaying {
            stop()
            return
        }
        isPlaying = true
        playTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.scrubberTime += 1.0 / 60.0
            if self.scrubberTime >= maxTime {
                self.scrubberTime = 0
            }
        }
    }

    func stop() {
        playTimer?.invalidate()
        playTimer = nil
        isPlaying = false
    }
}

struct GlassPillStoryboardScrubberCanvas: View {
    @StateObject private var model = GlassPillPreviewScrubberModel()
    @Namespace private var ns

    private var timingConfig: GlassPillTimingConfig {
        model.useReferenceTiming ? .referenceStoryboard : .standard
    }

    private var maxTime: TimeInterval {
        timingConfig.riseDuration + timingConfig.splitDelay + timingConfig.splitDuration + 2.4 + timingConfig.confirmExitDuration + 0.15
    }

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let item = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let fullW = geom.pillWidth(for: item.title)
        let palette = GlassPillPalette.resolve(
            preset: model.preset,
            colorTheme: .biophilicSage,
            kind: item.kind,
            colorScheme: model.colorScheme,
            reduceTransparency: model.reduceTransparency,
            increaseContrast: false
        )

        let phaseAndElapsed = resolveStoryboardPhase(at: model.scrubberTime, config: timingConfig)
        let state = GlassPillKinematics.frameState(
            phase: phaseAndElapsed.phase,
            elapsed: phaseAndElapsed.elapsed,
            config: timingConfig,
            isHovered: false,
            isPressed: false,
            reduceMotion: model.reduceMotion
        )

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Glass Pill Choreography Scrubber")
                    .font(.headline)
                Spacer()
                Text(String(format: "t = %.2fs (%@)", model.scrubberTime, phaseAndElapsed.label))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(.teal)
            }

            ZStack {
                GlassPillStoryboardBackdrop(
                    wakeProgress: state.wakeProgress,
                    wakeOriginXOffset: -fullW * 0.25,
                    pillHeight: geom.h,
                    preset: model.preset,
                    colorScheme: model.colorScheme
                )

                GlassPillSurfaceView(
                    item: item,
                    frameState: state,
                    geometry: geom,
                    palette: palette,
                    fullPillWidth: fullW,
                    riseTravelDistance: geom.riseTravel,
                    holdToConfirm: false,
                    holdProgress: 0,
                    isConfirmPressed: false,
                    isConfirmHovered: false,
                    reduceMotion: model.reduceMotion,
                    reduceTransparency: model.reduceTransparency,
                    increaseContrast: false,
                    usesNativeGlass: false,
                    glassNamespace: ns,
                    stepBadge: nil,
                    onPillTap: {},
                    onCheckTap: {},
                    onCheckPressChanged: { _ in }
                )
                .offset(y: -geom.riseTravel * 0.35)
            }
            .frame(height: 190)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 10) {
                Button(model.isPlaying ? "Pause" : "Play") {
                    model.togglePlayback(maxTime: maxTime)
                }
                Slider(value: $model.scrubberTime, in: 0...maxTime, step: 0.01)
                Picker("Palette", selection: $model.preset) {
                    ForEach(OrbColorPreset.allCases) { p in
                        Text(p.title).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            HStack(spacing: 16) {
                Toggle("Ref Timing (2.1s rise)", isOn: $model.useReferenceTiming)
                Toggle("Dark Mode", isOn: Binding(
                    get: { model.colorScheme == .dark },
                    set: { model.colorScheme = $0 ? .dark : .light }
                ))
                Toggle("Reduce Motion", isOn: $model.reduceMotion)
                Toggle("Reduce Transparency", isOn: $model.reduceTransparency)
            }
            .font(.system(size: 11))
        }
        .padding(16)
        .frame(width: 680)
        .onDisappear {
            model.stop()
        }
    }

    private func resolveStoryboardPhase(at t: TimeInterval, config: GlassPillTimingConfig) -> (phase: GlassPillPhase, elapsed: TimeInterval, label: String) {
        let riseEnd = config.riseDuration
        let splitEnd = riseEnd + config.splitDelay + config.splitDuration
        let holdEnd = splitEnd + 2.4
        if t < riseEnd {
            return (.entering(startedAt: .distantPast), t, "Entrance/Rise")
        } else if t < splitEnd {
            return (.splitting(startedAt: .distantPast), t - riseEnd, "Check Split")
        } else if t < holdEnd {
            return (.holding(startedAt: .distantPast), t - splitEnd, "Hold")
        } else {
            return (.confirmExiting(startedAt: .distantPast), t - holdEnd, "Confirm Merge")
        }
    }
}

// MARK: - Fixed Phase 1 Entrance Snapshots

struct GlassPillPhase1SnapshotsView: View {
    let preset: OrbColorPreset
    let colorScheme: ColorScheme
    let title: String
    @Namespace private var ns

    private let timestamps: [TimeInterval] = [0.00, 0.03, 0.07, 0.11, 0.15, 0.20, 0.35]

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let item = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let fullW = geom.pillWidth(for: item.title)
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: .biophilicSage,
            kind: item.kind,
            colorScheme: colorScheme,
            reduceTransparency: false,
            increaseContrast: false
        )

        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))

            HStack(spacing: 8) {
                ForEach(timestamps, id: \.self) { ts in
                    let state = GlassPillKinematics.frameState(
                        phase: .entering(startedAt: .distantPast),
                        elapsed: ts,
                        config: .referenceStoryboard,
                        isHovered: false,
                        isPressed: false,
                        reduceMotion: false
                    )
                    VStack(spacing: 4) {
                        ZStack {
                            GlassPillStoryboardBackdrop(
                                wakeProgress: state.wakeProgress,
                                wakeOriginXOffset: -fullW * 0.25,
                                pillHeight: geom.h,
                                preset: preset,
                                colorScheme: colorScheme
                            )
                            GlassPillSurfaceView(
                                item: item,
                                frameState: state,
                                geometry: geom,
                                palette: palette,
                                fullPillWidth: fullW,
                                riseTravelDistance: 0,
                                holdToConfirm: false,
                                holdProgress: 0,
                                isConfirmPressed: false,
                                isConfirmHovered: false,
                                reduceMotion: false,
                                reduceTransparency: false,
                                increaseContrast: false,
                                usesNativeGlass: false,
                                glassNamespace: ns,
                                stepBadge: nil,
                                onPillTap: {},
                                onCheckTap: {},
                                onCheckPressChanged: { _ in }
                            )
                        }
                        .frame(width: 175, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text(String(format: "t=%.2fs (w=%.0f%%)", ts, state.widthFraction * 100))
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
        }
        .padding(14)
    }
}

struct GlassPillPhase2RiseSplitSnapshotsView: View {
    let preset: OrbColorPreset
    let title: String
    @Namespace private var ns

    private let keyframes: [(label: String, phase: GlassPillPhase, elapsed: TimeInterval)] = [
        ("Start 0.00s", .entering(startedAt: .distantPast), 0.00),
        ("Mid-Rise 0.40s", .entering(startedAt: .distantPast), 0.40),
        ("90% Rise 1.20s", .entering(startedAt: .distantPast), 1.20),
        ("Settled 2.10s", .entering(startedAt: .distantPast), 2.10),
        ("Split +0.30s", .splitting(startedAt: .distantPast), 0.30),
        ("Glyph +0.55s", .splitting(startedAt: .distantPast), 0.55),
        ("Split Done", .splitting(startedAt: .distantPast), 0.72)
    ]

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let item = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let fullW = geom.pillWidth(for: item.title)
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: .biophilicSage,
            kind: item.kind,
            colorScheme: .dark,
            reduceTransparency: false,
            increaseContrast: false
        )

        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))

            HStack(spacing: 8) {
                ForEach(Array(keyframes.enumerated()), id: \.offset) { _, frame in
                    let state = GlassPillKinematics.frameState(
                        phase: frame.phase,
                        elapsed: frame.elapsed,
                        config: .referenceStoryboard,
                        isHovered: false,
                        isPressed: false,
                        reduceMotion: false
                    )
                    VStack(spacing: 4) {
                        ZStack {
                            GlassPillStoryboardBackdrop(
                                wakeProgress: state.wakeProgress,
                                wakeOriginXOffset: -fullW * 0.25,
                                pillHeight: geom.h,
                                preset: preset,
                                colorScheme: .dark
                            )
                            GlassPillSurfaceView(
                                item: item,
                                frameState: state,
                                geometry: geom,
                                palette: palette,
                                fullPillWidth: fullW,
                                riseTravelDistance: geom.riseTravel,
                                holdToConfirm: false,
                                holdProgress: 0,
                                isConfirmPressed: false,
                                isConfirmHovered: false,
                                reduceMotion: false,
                                reduceTransparency: false,
                                increaseContrast: false,
                                usesNativeGlass: false,
                                glassNamespace: ns,
                                stepBadge: nil,
                                onPillTap: {},
                                onCheckTap: {},
                                onCheckPressChanged: { _ in }
                            )
                            .offset(y: -geom.riseTravel * 0.35)
                        }
                        .frame(width: 215, height: 155)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text(frame.label)
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
        }
        .padding(14)
    }
}

struct GlassPillPhase3HoldMergeSnapshotsView: View {
    let preset: OrbColorPreset
    let title: String
    @Namespace private var ns

    private let keyframes: [(label: String, phase: GlassPillPhase, elapsed: TimeInterval, pressed: Bool, hold: Double)] = [
        ("Hold Ready", .holding(startedAt: .distantPast), 0.10, false, 0.0),
        ("Press 60%", .holding(startedAt: .distantPast), 0.25, true, 0.22),
        ("Hold 75%", .holding(startedAt: .distantPast), 0.45, true, 0.75),
        ("Merge 0.04s", .confirmExiting(startedAt: .distantPast), 0.04, true, 0.0),
        ("Bridge 0.10s", .confirmExiting(startedAt: .distantPast), 0.10, false, 0.0),
        ("Blur 0.16s", .confirmExiting(startedAt: .distantPast), 0.16, false, 0.0),
        ("Drop 0.22s", .confirmExiting(startedAt: .distantPast), 0.22, false, 0.0)
    ]

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let item = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let fullW = geom.pillWidth(for: item.title)
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: .biophilicSage,
            kind: item.kind,
            colorScheme: .dark,
            reduceTransparency: false,
            increaseContrast: false
        )

        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))

            HStack(spacing: 8) {
                ForEach(Array(keyframes.enumerated()), id: \.offset) { _, frame in
                    let state = GlassPillKinematics.frameState(
                        phase: frame.phase,
                        elapsed: frame.elapsed,
                        config: .referenceStoryboard,
                        isHovered: true,
                        isPressed: frame.pressed,
                        reduceMotion: false
                    )
                    VStack(spacing: 4) {
                        ZStack {
                            GlassPillStoryboardBackdrop(
                                wakeProgress: 0,
                                wakeOriginXOffset: 0,
                                pillHeight: geom.h,
                                preset: preset,
                                colorScheme: .dark
                            )
                            GlassPillSurfaceView(
                                item: item,
                                frameState: state,
                                geometry: geom,
                                palette: palette,
                                fullPillWidth: fullW,
                                riseTravelDistance: 0,
                                holdToConfirm: frame.hold > 0,
                                holdProgress: frame.hold,
                                isConfirmPressed: frame.pressed,
                                isConfirmHovered: frame.pressed,
                                reduceMotion: false,
                                reduceTransparency: false,
                                increaseContrast: false,
                                usesNativeGlass: false,
                                glassNamespace: ns,
                                stepBadge: nil,
                                onPillTap: {},
                                onCheckTap: {},
                                onCheckPressChanged: { _ in }
                            )
                        }
                        .frame(width: 215, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text(frame.label)
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
        }
        .padding(14)
    }
}

struct GlassPillPhase4ParkedOrbSnapshotsView: View {
    let preset: OrbColorPreset
    let title: String
    @Namespace private var ns

    private let flightTimes: [(label: String, elapsed: TimeInterval)] = [
        ("0.00s Split", 0.00),
        ("0.10s Merge", 0.10),
        ("0.22s Shrink", 0.22),
        ("0.40s Lift", 0.40),
        ("0.58s Dock", 0.58)
    ]

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let item = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")
        let fullW = geom.pillWidth(for: item.title)
        let palette = GlassPillPalette.resolve(
            preset: preset,
            colorTheme: .biophilicSage,
            kind: item.kind,
            colorScheme: .dark,
            reduceTransparency: false,
            increaseContrast: false
        )

        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))

            HStack(spacing: 8) {
                ForEach(flightTimes, id: \.elapsed) { frame in
                    let state = GlassPillKinematics.frameState(
                        phase: .parkedExiting(startedAt: .distantPast),
                        elapsed: frame.elapsed,
                        config: .referenceStoryboard,
                        isHovered: false,
                        isPressed: false,
                        reduceMotion: false
                    )
                    VStack(spacing: 4) {
                        ZStack {
                            GlassPillStoryboardBackdrop(
                                wakeProgress: 0,
                                wakeOriginXOffset: 0,
                                pillHeight: geom.h,
                                preset: preset,
                                colorScheme: .dark
                            )
                            GlassPillSurfaceView(
                                item: item,
                                frameState: state,
                                geometry: geom,
                                palette: palette,
                                fullPillWidth: fullW,
                                riseTravelDistance: 0,
                                holdToConfirm: false,
                                holdProgress: 0,
                                isConfirmPressed: false,
                                isConfirmHovered: false,
                                reduceMotion: false,
                                reduceTransparency: false,
                                increaseContrast: false,
                                usesNativeGlass: false,
                                glassNamespace: ns,
                                stepBadge: nil,
                                onPillTap: {},
                                onCheckTap: {},
                                onCheckPressChanged: { _ in }
                            )
                            .offset(y: 42 - (42 + 44) * state.parkedFlightProgress)
                        }
                        .frame(width: 190, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Text(frame.label)
                            .font(.system(size: 10, design: .monospaced))
                    }
                }

                VStack(spacing: 4) {
                    ZStack(alignment: .topTrailing) {
                        GlassPillStoryboardBackdrop(
                            wakeProgress: 0,
                            wakeOriginXOffset: 0,
                            pillHeight: geom.h,
                            preset: preset,
                            colorScheme: .dark
                        )
                        VStack(spacing: GlassPillKinematics.parkedOrbStackSpacing) {
                            ParkedOrbMiniBadgeView(
                                item: item,
                                geometry: geom,
                                preset: preset,
                                colorTheme: .biophilicSage,
                                isHovered: false
                            )
                            ParkedOrbMiniBadgeView(
                                item: WellnessReminderItem(title: "Blink", icon: "eye.fill", kind: "blink"),
                                geometry: geom,
                                preset: preset,
                                colorTheme: .biophilicSage,
                                isHovered: false
                            )
                            ParkedOrbMiniBadgeView(
                                item: WellnessReminderItem(title: "Sit Tall", icon: "figure.walk", kind: "posture"),
                                geometry: geom,
                                preset: preset,
                                colorTheme: .biophilicSage,
                                isHovered: true
                            )
                        }
                        .padding(.top, 12)
                        .padding(.trailing, 12)
                    }
                    .frame(width: 190, height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Text("Edge Stack (28pt+ min)")
                        .font(.system(size: 10, design: .monospaced))
                }
            }
        }
        .padding(14)
    }
}

struct GlassPillPhase5StackSnapshotsView: View {
    let preset: OrbColorPreset
    let title: String
    @Namespace private var ns

    var body: some View {
        let metrics = WellnessPopupMetrics(scale: 1.0)
        let geom = GlassPillGeometry(metrics: metrics)
        let topItem = WellnessReminderItem(title: "Take a deep breath", icon: "wind", kind: "breath")
        let bottomItem = WellnessReminderItem(title: "Drink some water", icon: "drop.fill", kind: "water")

        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))

            HStack(spacing: 8) {
                // 1. Staggered Entrance (t = 0.22s, bottom 0.15s staggered behind top)
                stackSnapshotTile(
                    label: "Stagger +0.22s",
                    preset: preset,
                    geom: geom,
                    topItem: topItem,
                    topState: GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.22, config: .referenceStoryboard),
                    topY: GlassPillKinematics.stackRowOffsetY(index: 0, count: 2, geometry: geom),
                    bottomItem: bottomItem,
                    bottomState: GlassPillKinematics.frameState(phase: .entering(startedAt: .distantPast), elapsed: 0.07, config: .referenceStoryboard),
                    bottomY: GlassPillKinematics.stackRowOffsetY(index: 1, count: 2, geometry: geom)
                )

                // 2. Settled 1.55h Stack
                stackSnapshotTile(
                    label: "1.55h Stack",
                    preset: preset,
                    geom: geom,
                    topItem: topItem,
                    topState: GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 0.1, config: .referenceStoryboard, isHovered: true),
                    topY: GlassPillKinematics.stackRowOffsetY(index: 0, count: 2, geometry: geom),
                    bottomItem: bottomItem,
                    bottomState: GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 0.1, config: .referenceStoryboard, isHovered: true),
                    bottomY: GlassPillKinematics.stackRowOffsetY(index: 1, count: 2, geometry: geom),
                    forceHideCheck: true
                )

                // 3. Top leaving (blur out + shrink) + survivor beginning 0.85h slide (t=0.14s)
                let slide014 = GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.14)
                stackSnapshotTile(
                    label: "Leave +0.14s",
                    preset: preset,
                    geom: geom,
                    topItem: topItem,
                    topState: GlassPillKinematics.frameState(phase: .confirmExiting(startedAt: .distantPast), elapsed: 0.14, config: .referenceStoryboard),
                    topY: GlassPillKinematics.stackRowOffsetY(index: 0, count: 2, geometry: geom),
                    bottomItem: bottomItem,
                    bottomState: GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.14, config: .referenceStoryboard),
                    bottomY: slide014,
                    forceHideCheck: true
                )

                // 4. Mid slide (0.38s) with check emerging
                let slide038 = GlassPillKinematics.stackSurvivorSlideOffsetY(fromDeltaY: geom.stackCollapseSlide, elapsed: 0.38)
                stackSnapshotTile(
                    label: "Slide +0.38s",
                    preset: preset,
                    geom: geom,
                    topItem: nil,
                    topState: nil,
                    topY: 0,
                    bottomItem: bottomItem,
                    bottomState: GlassPillKinematics.frameState(phase: .splitting(startedAt: .distantPast), elapsed: 0.38, config: .referenceStoryboard),
                    bottomY: slide038
                )

                // 5. Settled split pair
                stackSnapshotTile(
                    label: "Settled +0.75s",
                    preset: preset,
                    geom: geom,
                    topItem: nil,
                    topState: nil,
                    topY: 0,
                    bottomItem: bottomItem,
                    bottomState: GlassPillKinematics.frameState(phase: .holding(startedAt: .distantPast), elapsed: 0.1, config: .referenceStoryboard, isHovered: true),
                    bottomY: 0
                )
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private func stackSnapshotTile(
        label: String,
        preset: OrbColorPreset,
        geom: GlassPillGeometry,
        topItem: WellnessReminderItem?,
        topState: GlassPillFrameState?,
        topY: CGFloat,
        bottomItem: WellnessReminderItem,
        bottomState: GlassPillFrameState,
        bottomY: CGFloat,
        forceHideCheck: Bool = false
    ) -> some View {
        VStack(spacing: 4) {
            ZStack {
                GlassPillStoryboardBackdrop(
                    wakeProgress: 0,
                    wakeOriginXOffset: 0,
                    pillHeight: geom.h,
                    preset: preset,
                    colorScheme: .dark
                )
                if let topItem, let rawTop = topState {
                    let s = forceHideCheck ? strippedCheckState(rawTop) : rawTop
                    let topPalette = GlassPillPalette.resolve(preset: preset, colorTheme: .biophilicSage, kind: topItem.kind, colorScheme: .dark, reduceTransparency: false, increaseContrast: false)
                    GlassPillSurfaceView(
                        item: topItem,
                        frameState: s,
                        geometry: geom,
                        palette: topPalette,
                        fullPillWidth: geom.pillWidth(for: topItem.title),
                        riseTravelDistance: 24,
                        holdToConfirm: false,
                        holdProgress: 0,
                        isConfirmPressed: false,
                        isConfirmHovered: false,
                        reduceMotion: false,
                        reduceTransparency: false,
                        increaseContrast: false,
                        usesNativeGlass: false,
                        glassNamespace: ns,
                        stepBadge: nil,
                        onPillTap: {},
                        onCheckTap: {},
                        onCheckPressChanged: { _ in }
                    )
                    .offset(y: topY)
                }

                let bState = forceHideCheck ? strippedCheckState(bottomState) : bottomState
                let bottomPalette = GlassPillPalette.resolve(preset: preset, colorTheme: .biophilicSage, kind: bottomItem.kind, colorScheme: .dark, reduceTransparency: false, increaseContrast: false)
                GlassPillSurfaceView(
                    item: bottomItem,
                    frameState: bState,
                    geometry: geom,
                    palette: bottomPalette,
                    fullPillWidth: geom.pillWidth(for: bottomItem.title),
                    riseTravelDistance: 24,
                    holdToConfirm: false,
                    holdProgress: 0,
                    isConfirmPressed: false,
                    isConfirmHovered: false,
                    reduceMotion: false,
                    reduceTransparency: false,
                    increaseContrast: false,
                    usesNativeGlass: false,
                    glassNamespace: ns,
                    stepBadge: nil,
                    onPillTap: {},
                    onCheckTap: {},
                    onCheckPressChanged: { _ in }
                )
                .offset(y: bottomY)
            }
            .frame(width: 225, height: 155)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(label)
                .font(.system(size: 10, design: .monospaced))
        }
    }

    private func strippedCheckState(_ s: GlassPillFrameState) -> GlassPillFrameState {
        GlassPillFrameState(
            phase: s.phase,
            elapsed: s.elapsed,
            widthFraction: s.widthFraction,
            riseProgress: s.riseProgress,
            holdFloatOffsetY: 0,
            pillOffsetX: 0,
            pillOpacity: s.pillOpacity,
            textRevealProgress: s.textRevealProgress,
            textBlurRadius: s.textBlurRadius,
            textOpacity: s.textOpacity,
            textScaleX: s.textScaleX,
            iconOpacity: s.iconOpacity,
            iconScale: s.iconScale,
            checkEmergeProgress: 0,
            checkGlyphOpacity: 0,
            mergeBridgeProgress: 0,
            dropletCollapseProgress: s.dropletCollapseProgress,
            parkedFlightProgress: 0,
            wakeProgress: s.wakeProgress,
            ripples: s.ripples
        )
    }
}

struct GlassPillStoryboard_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            GlassPillStoryboardScrubberCanvas()
                .previewDisplayName("Glass Pill Interactive Scrubber")

            GlassPillPhase5StackSnapshotsView(
                preset: .reference,
                title: "Phase 5 Stack Collapse · Reference Palette (1.55h Pitch -> 0.85h Slide)"
            )
            .previewDisplayName("Stack Collapse · Reference")

            GlassPillPhase5StackSnapshotsView(
                preset: .irisTheme,
                title: "Phase 5 Stack Collapse · Iris Theme"
            )
            .previewDisplayName("Stack Collapse · Iris Theme")

            GlassPillPhase4ParkedOrbSnapshotsView(
                preset: .reference,
                title: "Phase 4 Parked Orb · Reference Palette (0.60s + Dock)"
            )
            .previewDisplayName("Parked Orb · Reference")

            GlassPillPhase4ParkedOrbSnapshotsView(
                preset: .irisTheme,
                title: "Phase 4 Parked Orb · Iris Theme (0.60s + Dock)"
            )
            .previewDisplayName("Parked Orb · Iris Theme")

            GlassPillPhase3HoldMergeSnapshotsView(
                preset: .reference,
                title: "Phase 3 Hold & Confirm Exit · Reference Palette (0.00 – 0.25s)"
            )
            .previewDisplayName("Hold & Merge · Reference")

            GlassPillPhase3HoldMergeSnapshotsView(
                preset: .irisTheme,
                title: "Phase 3 Hold & Confirm Exit · Iris Theme (0.00 – 0.25s)"
            )
            .previewDisplayName("Hold & Merge · Iris Theme")

            GlassPillPhase2RiseSplitSnapshotsView(
                preset: .reference,
                title: "Phase 2 Rise & Split · Reference Palette"
            )
            .previewDisplayName("Rise & Split · Reference")

            GlassPillPhase2RiseSplitSnapshotsView(
                preset: .irisTheme,
                title: "Phase 2 Rise & Split · Iris Theme"
            )
            .previewDisplayName("Rise & Split · Iris Theme")

            GlassPillPhase1SnapshotsView(
                preset: .reference,
                colorScheme: .dark,
                title: "Phase 1 Entrance · Reference Palette (0.00 – 0.35s)"
            )
            .previewDisplayName("Entrance · Reference")

            GlassPillPhase1SnapshotsView(
                preset: .irisTheme,
                colorScheme: .dark,
                title: "Phase 1 Entrance · Iris Theme Dark (0.00 – 0.35s)"
            )
            .previewDisplayName("Entrance · Iris Theme Dark")

            GlassPillPhase1SnapshotsView(
                preset: .irisTheme,
                colorScheme: .light,
                title: "Phase 1 Entrance · Iris Theme Light (0.00 – 0.35s)"
            )
            .previewDisplayName("Entrance · Iris Theme Light")
        }
    }
}

#endif
