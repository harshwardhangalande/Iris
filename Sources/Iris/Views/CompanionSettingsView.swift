import SwiftUI

public struct CompanionSettingsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var stats = StatsManager.shared
    @ObservedObject var wellness = WellnessManager.shared
    @ObservedObject var meetingDetector = MeetingDetector.shared
    @ObservedObject var mastery = SpecialtyMasteryStore.shared
    @ObservedObject var vm: SettingsViewModel

    init(vm: SettingsViewModel = .shared) {
        self.vm = vm
    }

    private var relationshipLevel: Int {
        DialogueContext.live(character: settings.activeMascot).relationshipLevel
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 20) {
                headerRow

                // Global Companion Mode Switch (applies app-wide)
                companionCard(title: "Companion Mode") {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable Companion app-wide")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Text(settings.companionEnabled
                                 ? "Show mascots, sanctuary perks, and companion voice across popups, Dynamic Island, timer, breaks, and celebrations."
                                 : "Off app-wide — clean native icons replace mascots across popups, Dynamic Island, popover, breaks, and celebrations.")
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
                }

                if settings.companionEnabled {
                    // 1. Companion Showcase Cards (Sample Voice Lines + Live Bench)
                companionCard(title: "Mascot Character Showcase (5 Companions)") {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Pick by visual charm and written voice. Switch companions anytime without resetting stats:")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        HStack(alignment: .top, spacing: 8) {
                            ForEach(MascotCharacter.allCases) { character in
                                mascotChoiceCard(character: character)
                            }
                        }
                        .padding(.vertical, 2)

                        selectedCompanionBench
                    }
                }

                // 2. Voice, Chattiness & Tone Controls
                companionCard(title: "Companion Voice & Frequency") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $settings.contextualCopyEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Witty contextual microcopy")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Voiced lines aware of time of day, streaks, and habits. Turn off for plain neutral text.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        if settings.contextualCopyEnabled {
                            Divider().opacity(0.35)

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Chattiness")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                Picker("", selection: $settings.companionChattiness) {
                                    ForEach(CompanionChattiness.allCases) { level in
                                        Text(level.title).tag(level)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()

                                Text(settings.companionChattiness.description)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Divider().opacity(0.35)

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Tone")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                Picker("", selection: $settings.companionTone) {
                                    ForEach(DialogueTone.allCases) { tone in
                                        Text(tone.title).tag(tone)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()

                                Text(settings.companionTone.description)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }

                            Divider().opacity(0.35)

                            Toggle(isOn: $settings.squadModeEnabled) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Squad mode (guest specialists)")
                                        .font(.system(size: 13, weight: .medium))
                                    Text("Matching wellness popups invite each specialist (Ollie for Blink, Barnaby for Water, Pip for Stretch, Koa for Posture/Breath, Finley late night) while \(settings.activeMascot.name) stays home. Respects Chattiness & Smart Pause.")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .toggleStyle(.checkbox)
                        }
                    }
                }

                // 3. Companion Sound Cues & Chimes (Moved & Extended)
                companionCard(title: "Companion Audio & Tactile Chimes") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $settings.tactileSoundDelightsEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Tactile micro-delight chimes")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Soft confirmation chimes on tiny wins, pillar taps, and companion interactions.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)

                        Divider().opacity(0.35)

                        HStack(alignment: .center, spacing: 12) {
                            Toggle(isOn: $settings.mascotSoundsEnabled) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Companion signature animal sounds")
                                        .font(.system(size: 13, weight: .medium))
                                    Text("Brief (<1s) non-verbal cue on break start, break finish, streak milestone, and pets. Never on routine popups.")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .toggleStyle(.checkbox)
                            .disabled(!settings.tactileSoundDelightsEnabled)

                            Spacer()

                            Button(action: {
                                MascotAudioCuePlayer.shared.playIfAllowed(event: .settingsPreview, character: settings.activeMascot)
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Play Cue")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                }
                            }
                            .pressable3D(variant: .secondary, cornerRadius: 8, depth: 2)
                            .disabled(!settings.mascotSoundsEnabled || !DialogueEngine.shared.hasDialogueBank(for: settings.activeMascot))
                            .help("Plays \(settings.activeMascot.name)'s short cue when unmuted")
                        }

                        if meetingDetector.isMeetingOrRecordingActive {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(PlayfulColor.secondary)
                                    .frame(width: 7, height: 7)
                                Text("Smart Pause active (\(meetingDetector.activeReason ?? "Call")) — companion speech & cues muted")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundColor(PlayfulColor.secondary)
                            }
                        }
                    }
                }
                }
            }
            .padding(24)
        }
        .onDisappear {
            vm.clearBenchSpeech()
        }
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(PlayfulColor.secondary)
                    .frame(width: 28, height: 28)
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Companion")
                    .font(.title3.bold())
                Text("Written personality, relationship unlocks, and quiet signature sound cues")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
            }
        }
    }

    private var selectedCompanionBench: some View {
        let style = CompanionVoiceStyle.forCharacter(settings.activeMascot)
        let activeMood: MascotMood = vm.isBenchPetCelebrating
            ? .celebrating
            : (vm.benchSceneMood ?? vm.testMascotMood)
        let activeAction: String? = vm.isBenchPetCelebrating
            ? nil
            : (vm.benchSceneActionKind ?? vm.testEmoteKind)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                CompanionSanctuaryHabitatView(
                    lifetimeActions: stats.lifetimeRestActionsCount,
                    mood: activeMood,
                    actionKind: activeAction,
                    mascotSize: 60
                ) {
                    vm.triggerBenchPet(
                        character: settings.activeMascot,
                        eyeScore: stats.todayStats.eyeScore,
                        streakDays: stats.currentStreakDays
                    )
                }
                .accessibilityLabel("\(settings.activeMascot.name). Tap to pet.")

                VStack(alignment: .leading, spacing: 5) {
                    let specialty = settings.activeMascot.specialty
                    let masteryCount = mastery.count(for: specialty)
                    let masteryTier = SpecialtyMasteryStore.tier(forCount: masteryCount)
                    let nextTarget = SpecialtyMasteryStore.nextTarget(forCount: masteryCount)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(settings.activeMascot.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))

                        HStack(spacing: 5) {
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
                                    Text("Lv.\(relationshipLevel) · \(stats.currentIdentityRank.rawValue)")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(PlayfulColor.secondary)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PlayfulColor.secondary.opacity(0.16)))
                            }
                            .buttonStyle(.plain)
                            .help("Relationship tier unlocks extra lore & mini-scenes as you complete rests")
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

                            HStack(spacing: 3) {
                                Image(systemName: specialty.iconName)
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(specialty.badgeTitle(forTier: masteryTier))
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundColor(PlayfulColor.primary)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(PlayfulColor.primary.opacity(0.14)))
                        }
                    }

                    if let petQuip = vm.benchPetReaction {
                        Text("“\(petQuip)”")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundColor(PlayfulColor.secondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(PlayfulColor.secondary.opacity(0.14))
                            )
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(style.bubbleTransition(reduceMotion: reduceMotion))
                            .animation(style.bubbleAnimation(reduceMotion: reduceMotion), value: petQuip)
                            .accessibilityLabel("\(settings.activeMascot.name) says: \(petQuip)")
                    } else if let activeKind = vm.testEmoteKind {
                        let acc = MascotActionAccessory.forAction(kind: activeKind, character: settings.activeMascot)
                        HStack(spacing: 5) {
                            Text(acc.emoji)
                                .font(.system(size: 10))
                            Text("Emote: \(acc.emoteTitle)")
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

                    // Specialty Mastery Progress + Tip of the Day
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: specialty.iconName)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(PlayfulColor.primary)
                            Text("\(specialty.title) Mastery · Tier \(masteryTier)/4")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)

                            Spacer()

                            Text(nextTarget.map { "\(masteryCount)/\($0) completed" } ?? "\(masteryCount) completed (Max)")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.secondary)

                            Button(action: {
                                vm.triggerSpecialtyEmote(character: settings.activeMascot)
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 8.5, weight: .bold))
                                    Text("Specialty emote")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                }
                                .foregroundColor(PlayfulColor.primary)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(PlayfulColor.primary.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                            .fixedSize(horizontal: true, vertical: false)
                            .help("Preview \(settings.activeMascot.name)'s signature \(specialty.title) emote and today's tip (skips never subtract progress)")
                        }

                        let tierFloor = SpecialtyMasteryStore.tierThresholds[max(0, min(SpecialtyMasteryStore.tierThresholds.count - 1, masteryTier - 1))]
                        let spanDenominator = max(1, (nextTarget ?? max(tierFloor + 1, masteryCount)) - tierFloor)
                        let fraction = nextTarget == nil
                            ? 1.0
                            : max(0.0, min(1.0, Double(masteryCount - tierFloor) / Double(spanDenominator)))

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.1))
                                Capsule()
                                    .fill(PlayfulColor.primary)
                                    .frame(width: max(fraction > 0 ? 6 : 0, geo.size.width * CGFloat(fraction)))
                            }
                        }
                        .frame(height: 5)

                        if let dailyTip = DialogueEngine.shared.tipOfTheDay(
                            for: settings.activeMascot,
                            context: DialogueContext.live(character: settings.activeMascot)
                        ) {
                            HStack(alignment: .top, spacing: 5) {
                                Text("Tip of the day:")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(PlayfulColor.primary)
                                Text(dailyTip.text)
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.top, 1)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.45))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                    HStack(spacing: 5) {
                        Text("Test mood:")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: true, vertical: false)

                        moodFilterPill(title: "Idle", mood: .idle)
                        moodFilterPill(title: "Break", mood: .encouraging)
                        moodFilterPill(title: "Celebrate", mood: .celebrating)
                        moodFilterPill(title: "Sleepy", mood: .sleepy)

                        Button(action: {
                            vm.triggerTestLine(character: settings.activeMascot)
                        }) {
                            HStack(spacing: 3.5) {
                                Image(systemName: "text.bubble.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text("Test line")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundColor(PlayfulColor.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(PlayfulColor.secondary.opacity(0.18))
                            )
                        }
                        .buttonStyle(.plain)
                        .fixedSize(horizontal: true, vertical: false)
                        .help("Sample a line and optional signature cue in \(settings.activeMascot.name)'s voice")
                    }
                    .padding(.top, 3)
                }
            }

            // Sanctuary Props Strip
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

            // 5 Popups & Unique Emotes Gallery Row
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

                        Text("Tap a card to preview or run all 5:")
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

    private func mascotChoiceCard(character: MascotCharacter) -> some View {
        let isSelected = settings.activeMascot == character
        let sampleQuote = DialogueEngine.shared.sampleQuote(for: character)

        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            settings.activeMascot = character
            MascotAudioCuePlayer.shared.playIfAllowed(event: .settingsPreview, character: character)
            wellness.triggerAllRemindersPreview(character: character)
        }) {
            VStack(spacing: 5) {
                IrisMascotView(size: 36, mood: .encouraging, character: character)
                    .frame(width: 42, height: 42)

                Text(character.name)
                    .font(.system(size: 11, weight: isSelected ? .heavy : .semibold, design: .rounded))
                    .foregroundColor(isSelected ? .primary : .secondary)
                    .lineLimit(1)

                Text(character.specialty.shortLabel)
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundColor(PlayfulColor.primary.opacity(isSelected ? 1.0 : 0.85))
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(PlayfulColor.primary.opacity(isSelected ? 0.16 : 0.09)))

                if let quote = sampleQuote {
                    Text("“\(quote)”")
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 30, alignment: .top)
                } else {
                    Text(character.description)
                        .font(.system(size: 8.5, weight: .regular, design: .rounded))
                        .foregroundColor(.secondary.opacity(0.7))
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 30, alignment: .top)
                }

                Text(isSelected ? "Active" : "Select")
                    .font(.system(size: 9, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundColor(isSelected ? PlayfulColor.mintGreen : .secondary.opacity(0.6))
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
        .accessibilityLabel("\(character.title). \(sampleQuote ?? character.description)")
    }

    private func moodFilterPill(title: String, mood: MascotMood) -> some View {
        let isSelected = vm.testEmoteKind == nil && vm.testMascotMood == mood && vm.benchSceneMood == nil
        return Button(action: {
            HapticFeedbackService.shared.buttonTap()
            vm.testEmoteKind = nil
            vm.benchSceneMood = nil
            vm.benchSceneActionKind = nil
            vm.testMascotMood = mood
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .bold : .medium, design: .rounded))
                .lineLimit(1)
                .foregroundColor(isSelected ? .white : .secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(isSelected ? PlayfulColor.mintGreen : Color(nsColor: .controlBackgroundColor).opacity(0.6))
                )
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func companionCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.primary)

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
}
