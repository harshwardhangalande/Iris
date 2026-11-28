import Foundation
import Testing
@testable import Iris

@Suite("Mascot Dialogue Engine & Sound Gate Tests")
struct DialogueEngineTests {

    private final class MockBankProvider: DialogueBankProviding {
        var banks: [MascotCharacter: CharacterDialogueBank] = [:]

        func bank(for character: MascotCharacter) -> CharacterDialogueBank? {
            banks[character]
        }

        func sampleLine(for character: MascotCharacter) -> String? {
            banks[character]?.lines.first(where: { $0.situation == .sampleCard })?.text
        }
    }

    private func makeIsolatedDefaults(suite: String = UUID().uuidString) -> UserDefaults {
        let defaults = UserDefaults(suiteName: "iris.test.\(suite)")!
        defaults.removePersistentDomain(forName: "iris.test.\(suite)")
        return defaults
    }

    private func makeDate(year: Int = 2026, month: Int = 11, day: Int = 26, hour: Int = 14) -> Date {
        var cal = POSIXDateFormatters.gregorianCalendar
        cal.timeZone = .current
        let comps = DateComponents(year: year, month: month, day: day, hour: hour, minute: 0)
        return cal.date(from: comps) ?? Date()
    }

    @Test("Anti-repeat avoids repeats within window N and persists across engine instances")
    func antiRepeatPersistsAcrossInstances() {
        let suiteName = UUID().uuidString
        let provider = MockBankProvider()
        let lines = [
            DialogueLine(id: "k1", situation: .tapPet, text: "Alpha first line.", rarity: .common, tone: .gentle),
            DialogueLine(id: "k2", situation: .tapPet, text: "Beta second line.", rarity: .common, tone: .gentle),
            DialogueLine(id: "k3", situation: .tapPet, text: "Gamma third line.", rarity: .common, tone: .gentle),
            DialogueLine(id: "k4", situation: .tapPet, text: "Delta fourth line.", rarity: .common, tone: .gentle),
            DialogueLine(id: "k5", situation: .tapPet, text: "Epsilon fifth line.", rarity: .common, tone: .gentle)
        ]
        provider.banks[.koa] = CharacterDialogueBank(
            character: "koa",
            version: 1,
            sampleCardLineKey: "k1",
            lines: lines,
            scenes: []
        )

        let ctx = DialogueContext(character: .koa, date: makeDate())
        var pickedIDs: [String] = []

        for step in 0..<5 {
            // Re-instantiate engine every pick to prove UserDefaults persistence works across restarts
            let defaults = UserDefaults(suiteName: "iris.test.\(suiteName)")!
            let engine = DialogueEngine(defaults: defaults, bankProvider: provider)
            let delivery = engine.deliver(
                situation: .tapPet,
                context: ctx,
                forceSpeak: true,
                weightedRandomIndex: { _ in 0 }
            )
            if case .line(let id, _, _) = delivery {
                pickedIDs.append(id)
            } else {
                Issue.record("Expected line at step \(step)")
            }
        }

        #expect(Set(pickedIDs).count == 5)
        UserDefaults(suiteName: "iris.test.\(suiteName)")?.removePersistentDomain(forName: "iris.test.\(suiteName)")
    }

    @Test("Never repeats the same opening word twice in a row")
    func noConsecutiveIdenticalOpeningWords() {
        let defaults = makeIsolatedDefaults()
        let provider = MockBankProvider()
        provider.banks[.finley] = CharacterDialogueBank(
            character: "finley",
            version: 1,
            sampleCardLineKey: "f1",
            lines: [
                DialogueLine(id: "f1", situation: .wellnessBlink, text: "pebble says blink now."),
                DialogueLine(id: "f2", situation: .wellnessBlink, text: "Pebble noticed zero blinks."),
                DialogueLine(id: "f3", situation: .wellnessBlink, text: "blink gently, please.")
            ],
            scenes: []
        )

        let engine = DialogueEngine(defaults: defaults, bankProvider: provider)
        let ctx = DialogueContext(character: .finley, date: makeDate())

        let first = engine.deliver(situation: .wellnessBlink, context: ctx, forceSpeak: true, weightedRandomIndex: { _ in 0 })
        // f1 starts with "pebble"; second pick has both f2 ("Pebble") and f3 ("blink") unpicked,
        // so it must skip f2 and choose f3 because f2 shares normalized opening word "pebble".
        let second = engine.deliver(situation: .wellnessBlink, context: ctx, forceSpeak: true, weightedRandomIndex: { _ in 0 })

        guard case .line(let id1, _, _) = first, case .line(let id2, _, _) = second else {
            Issue.record("Expected two lines")
            return
        }
        #expect(id1 == "f1")
        #expect(id2 == "f3")
    }

    @Test("Weighted rarity selection strongly favors common > uncommon > rare")
    func rarityWeightsWorkAccurately() {
        let defaults = makeIsolatedDefaults()
        let provider = MockBankProvider()
        provider.banks[.koa] = CharacterDialogueBank(
            character: "koa",
            version: 1,
            sampleCardLineKey: "c1",
            lines: [
                DialogueLine(id: "c1", situation: .breakStart, text: "one common line", rarity: .common),
                DialogueLine(id: "u1", situation: .breakStart, text: "two uncommon line", rarity: .uncommon),
                DialogueLine(id: "r1", situation: .breakStart, text: "three rare line", rarity: .rare)
            ],
            scenes: []
        )
        let ctx = DialogueContext(character: .koa, date: makeDate())
        let engine = DialogueEngine(defaults: defaults, bankProvider: provider)

        // Weights sum to 10 + 4 + 1 = 15: indices 0..9 -> c1, 10..13 -> u1, 14 -> r1
        let dCommon = engine.deliver(situation: .breakStart, context: ctx, forceSpeak: true, weightedRandomIndex: { _ in 5 })
        engine.resetHistory()
        let dUncommon = engine.deliver(situation: .breakStart, context: ctx, forceSpeak: true, weightedRandomIndex: { _ in 11 })
        engine.resetHistory()
        let dRare = engine.deliver(situation: .breakStart, context: ctx, forceSpeak: true, weightedRandomIndex: { _ in 14 })

        #expect(dCommon == .line(id: "c1", text: "one common line", rarity: .common))
        #expect(dUncommon == .line(id: "u1", text: "two uncommon line", rarity: .uncommon))
        #expect(dRare == .line(id: "r1", text: "three rare line", rarity: .rare))
    }

    @Test("Condition filtering respects time bucket, streak range, weekday, relationship, absence, and skippedYesterday")
    func conditionFilteringMatchesOnlyQualifiedLines() {
        let defaults = makeIsolatedDefaults()
        let provider = MockBankProvider()

        // 2026-11-26 is a Thursday (weekday 5) at 23:00 (late_night_owl)
        let nightDate = makeDate(year: 2026, month: 11, day: 26, hour: 23)
        let qualified = DialogueLine(
            id: "qualified",
            situation: .lateNight,
            text: "late thursday streak {streak}",
            rarity: .common,
            tone: .cheeky,
            conditions: DialogueCondition(
                timeBuckets: [.lateNightOwl],
                minStreak: 5,
                maxStreak: 20,
                weekdays: [5],
                minBreaksToday: 2,
                minContinuousMinutes: 30,
                minAbsenceDays: 0,
                skippedYesterday: true,
                minRelationshipLevel: 3
            )
        )
        let wrongBucket = DialogueLine(
            id: "wrongBucket",
            situation: .lateNight,
            text: "early morning only",
            conditions: DialogueCondition(timeBuckets: [.earlyMorning])
        )
        let tooHighLevel = DialogueLine(
            id: "tooHighLevel",
            situation: .lateNight,
            text: "master only",
            conditions: DialogueCondition(minRelationshipLevel: 5)
        )
        provider.banks[.finley] = CharacterDialogueBank(
            character: "finley",
            version: 1,
            sampleCardLineKey: "qualified",
            lines: [wrongBucket, tooHighLevel, qualified],
            scenes: []
        )

        let engine = DialogueEngine(defaults: defaults, bankProvider: provider)

        // Level 3 requires >= 20 totalRests (rhythmKeeper)
        let cheekyCtx = DialogueContext(
            character: .finley,
            date: nightDate,
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: 7,
            breaksToday: 3,
            totalRests: 25,
            continuousWorkMinutes: 45,
            skippedYesterday: true,
            tone: .cheeky
        )
        let matched = engine.deliver(situation: .lateNight, context: cheekyCtx, forceSpeak: true)
        #expect(matched == .line(id: "qualified", text: "late thursday streak 7", rarity: .common))

        // Gentle tone must exclude cheeky line and fall back safely
        let gentleCtx = DialogueContext(
            character: .finley,
            date: nightDate,
            calendar: POSIXDateFormatters.gregorianCalendar,
            streakDays: 7,
            breaksToday: 3,
            totalRests: 25,
            continuousWorkMinutes: 45,
            skippedYesterday: true,
            tone: .gentle
        )
        let filteredForGentle = engine.filterLines([qualified], situation: .lateNight, context: gentleCtx)
        #expect(filteredForGentle.isEmpty)
    }

    @Test("Token interpolation replaces all supported tokens")
    func tokenInterpolationWorks() {
        let engine = DialogueEngine(defaults: makeIsolatedDefaults(), bankProvider: MockBankProvider())
        let ctx = DialogueContext(
            character: .koa,
            streakDays: 9,
            breaksToday: 4,
            dailyGoal: 8,
            totalRests: 42,
            continuousWorkMinutes: 55,
            daysSinceLastOpen: 3
        )

        let rendered = engine.formatTokens(
            "{mascot}: {breaksToday}/{goal} today, {streak}d streak, {totalRests} lifetime, {continuousMins}m flow, {daysAway}d away",
            context: ctx
        )
        #expect(rendered == "Koa: 4/8 today, 9d streak, 42 lifetime, 55m flow, 3d away")
    }

    @Test("Smart Pause, Quiet chattiness, and microcopy OFF fallback behave safely")
    func silenceAndFallbackRules() {
        let defaults = makeIsolatedDefaults()
        let provider = MockBankProvider()
        provider.banks[.koa] = CharacterDialogueBank(
            character: "koa",
            version: 1,
            sampleCardLineKey: "k1",
            lines: [
                DialogueLine(id: "k1", situation: .idleChatter, text: "sleepy chat..."),
                DialogueLine(id: "k2", situation: .wellnessWater, text: "sip softly...")
            ],
            scenes: []
        )
        let engine = DialogueEngine(defaults: defaults, bankProvider: provider)

        let meetingCtx = DialogueContext(character: .koa, isSmartPauseActive: true)
        #expect(engine.deliver(situation: .idleChatter, context: meetingCtx) == nil)
        #expect(engine.deliver(situation: .wellnessWater, context: meetingCtx) == nil)

        let quietCtx = DialogueContext(character: .koa, chattiness: .quiet)
        #expect(engine.deliver(situation: .idleChatter, context: quietCtx) == nil)

        let microcopyOffCtx = DialogueContext(character: .koa, contextualCopyEnabled: false)
        let plainWater = engine.deliverLine(situation: .wellnessWater, context: microcopyOffCtx)
        #expect(plainWater == "Drink some water")
    }

    @Test("MascotAudioCuePlayer enforces system mute, Smart Pause, tactile chimes, and mascot toggle")
    func audioCueGating() {
        let player = MascotAudioCuePlayer.shared
        #expect(player.shouldPlayCue(
            event: .tapPet,
            soundEnabled: true,
            tactileDelightsEnabled: true,
            mascotSoundsEnabled: true,
            isSystemMuted: false,
            isMeetingActive: false,
            autoMuteVideo: true,
            isVideoPlaying: false
        ) == true)

        #expect(player.shouldPlayCue(
            event: .tapPet,
            soundEnabled: true,
            tactileDelightsEnabled: true,
            mascotSoundsEnabled: true,
            isSystemMuted: true,
            isMeetingActive: false,
            autoMuteVideo: true,
            isVideoPlaying: false
        ) == false)

        #expect(player.shouldPlayCue(
            event: .breakStart,
            soundEnabled: true,
            tactileDelightsEnabled: true,
            mascotSoundsEnabled: true,
            isSystemMuted: false,
            isMeetingActive: true,
            autoMuteVideo: true,
            isVideoPlaying: false
        ) == false)

        #expect(player.shouldPlayCue(
            event: .tapPet,
            soundEnabled: true,
            tactileDelightsEnabled: false,
            mascotSoundsEnabled: true,
            isSystemMuted: false,
            isMeetingActive: false,
            autoMuteVideo: true,
            isVideoPlaying: false
        ) == false)

        #expect(player.shouldPlayCue(
            event: .breakComplete,
            soundEnabled: true,
            tactileDelightsEnabled: true,
            mascotSoundsEnabled: false,
            isSystemMuted: false,
            isMeetingActive: false,
            autoMuteVideo: true,
            isVideoPlaying: false
        ) == false)
    }

    @Test("Bundled JSON banks obey schema, uniqueness, length (<70 popups), banned phrase, and token rules")
    func validateBundledJSONBanks() {
        let loader = DialogueBankLoader.shared
        loader.evictCache()

        let bannedSubstrings = [
            "time to", "don't forget", "remember to", "you've got this",
            "self-care", "level up", "supercharge", "crush your goals",
            "glowing rectangle", "un-turtle", "digital ergonomics",
            "stay hydrated", "quick reminder", "friendly reminder",
            "treat yourself", "make it count", "here's to", "unleash",
            "—", "calorie", "calories", "weight loss", "fasting",
            "dieting", "diagnose", "diagnosis", "glaucoma", "myopia",
            "medical advice", "curative", "prevent disease"
        ]
        let bannedWordsPattern = try? NSRegularExpression(pattern: "\\b(cure|cures|cured|diet|weight|restrict|restrictive)\\b", options: [.caseInsensitive])
        let requiredSituations = Set(DialogueSituation.allCases)
        let allowedTokens: Set<String> = [
            "{streak}", "{breaksToday}", "{goal}", "{totalRests}",
            "{continuousMins}", "{daysAway}", "{mascot}"
        ]

        // All 5 companions must be present with full specialties and tips
        var validatedCount = 0
        for character in MascotCharacter.allCases {
            guard let bank = loader.bank(for: character) else { continue }
            validatedCount += 1

            #expect(bank.character == character.rawValue)
            #expect(bank.specialty == character.specialty)
            #expect(!(bank.specialtyBadgeTitle ?? "").isEmpty)
            #expect(!bank.sampleCardLineKey.isEmpty)

            let tips = bank.specialtyTips ?? []
            #expect(tips.count >= 12, "Expected >=12 specialty tips for \(character.rawValue), got \(tips.count)")
            let tipTiers = Set(tips.map(\.minMasteryTier))
            #expect(tipTiers.isSuperset(of: [1, 2, 3, 4]), "Expected specialty tips across tiers 1-4 for \(character.rawValue)")
            let tipIDs = tips.map(\.id)
            #expect(Set(tipIDs).count == tipIDs.count, "Duplicate tip IDs in \(character.rawValue)")

            for tip in tips {
                let lower = tip.text.lowercased()
                for banned in bannedSubstrings {
                    #expect(!lower.contains(banned), "Banned phrase '\(banned)' found in tip \(tip.id): \(tip.text)")
                }
                if let regex = bannedWordsPattern {
                    let range = NSRange(location: 0, length: tip.text.utf16.count)
                    #expect(regex.firstMatch(in: tip.text, range: range) == nil, "Banned word found in tip \(tip.id): \(tip.text)")
                }
                if character == .finley || character == .koa {
                    #expect(!tip.text.contains("!"), "Unexpected exclamation mark in tip \(tip.id)")
                }
            }

            let ids = bank.lines.map(\.id)
            #expect(Set(ids).count == ids.count, "Duplicate line IDs in \(character.rawValue)")

            let grouped = Dictionary(grouping: bank.lines, by: \.situation)
            for situation in requiredSituations where situation != .sampleCard {
                let count = grouped[situation]?.count ?? 0
                #expect(count >= 10, "Expected >=10 lines for \(character.rawValue).\(situation.rawValue), got \(count)")
            }

            let sampleExists = bank.lines.contains(where: { $0.id == bank.sampleCardLineKey })
            #expect(sampleExists, "Missing sampleCardLineKey for \(character.rawValue)")

            for line in bank.lines {
                let lower = line.text.lowercased()
                for banned in bannedSubstrings {
                    #expect(!lower.contains(banned), "Banned phrase '\(banned)' found in \(line.id): \(line.text)")
                }
                if let regex = bannedWordsPattern {
                    let range = NSRange(location: 0, length: line.text.utf16.count)
                    #expect(regex.firstMatch(in: line.text, range: range) == nil, "Banned word found in \(line.id): \(line.text)")
                }
                if line.situation.rawValue.hasPrefix("wellness_") {
                    #expect(line.text.count < 70, "Popup line >=70 chars in \(line.id): \(line.text.count)")
                }
                if character == .finley {
                    #expect(!line.text.contains("!"), "Finley should stay deadpan without exclamation marks: \(line.id)")
                }
                if character == .koa {
                    #expect(!line.text.contains("!"), "Koa stays calm without exclamation marks: \(line.id)")
                }
                // Check any {brace} tokens are valid
                var start = line.text.startIndex
                while let open = line.text[start...].firstIndex(of: "{"),
                      let close = line.text[open...].firstIndex(of: "}") {
                    let token = String(line.text[open...close])
                    #expect(allowedTokens.contains(token), "Unknown token \(token) in \(line.id)")
                    start = line.text.index(after: close)
                }
            }

            #expect(bank.scenes.count >= 2, "Expected >=2 mini-scenes for \(character.rawValue)")
            #expect(bank.scenes.contains(where: { $0.conditions?.requiresSquadMode == true }), "Expected Squad cross-mascot banter scene for \(character.rawValue)")
            loader.evictCache()
        }

        #expect(validatedCount == MascotCharacter.allCases.count, "All 5 companion dialogue banks must be present and valid")

        let samples = Set(MascotCharacter.allCases.compactMap { loader.sampleLine(for: $0) })
        #expect(samples.count == MascotCharacter.allCases.count, "Each mascot should have a distinct sample card quote")
    }

    @Test("SpecialtyMasteryStore tracks per-domain completions, tiers, and PlannedBreak categories")
    func specialtyMasteryTrackingAndTiers() {
        let store = SpecialtyMasteryStore(defaults: makeIsolatedDefaults())
        #expect(SpecialtyMasteryStore.tier(forCount: 0) == 1)
        #expect(SpecialtyMasteryStore.tier(forCount: 4) == 1)
        #expect(SpecialtyMasteryStore.tier(forCount: 5) == 2)
        #expect(SpecialtyMasteryStore.tier(forCount: 19) == 2)
        #expect(SpecialtyMasteryStore.tier(forCount: 20) == 3)
        #expect(SpecialtyMasteryStore.tier(forCount: 50) == 4)

        let midday = makeDate(hour: 13)
        store.recordWellnessCompletion(kind: "blink", date: midday)
        store.recordBreakCompletion(type: .shortBreak, date: midday)
        #expect(store.count(for: .eyeCare) == 2)

        store.recordBreakCompletion(type: .custom(duration: 1800, title: "Lunch Break"), date: midday)
        store.recordBreakCompletion(type: .custom(duration: 1800, title: "Dinner Break"), date: midday)
        store.recordWellnessCompletion(kind: "water", date: midday)
        #expect(store.count(for: .hydrationFuel) == 3)

        store.recordBreakCompletion(type: .custom(duration: 2700, title: "Gym"), date: midday)
        store.recordWellnessCompletion(kind: "stretch", date: midday)
        #expect(store.count(for: .movement) == 2)

        let lateNight = makeDate(hour: 23)
        store.recordWellnessCompletion(kind: "breath", date: lateNight)
        store.recordBreakCompletion(type: .custom(duration: 900, title: "Wind Down"), date: lateNight)
        #expect(store.count(for: .restReset) == 2)
    }

    @Test("Tip of the day is deterministic per day and gates by Tone, Mastery, and Microcopy")
    func tipOfTheDayGatingAndDeterminism() {
        let provider = MockBankProvider()
        provider.banks[.ollie] = CharacterDialogueBank(
            character: "ollie",
            version: 2,
            sampleCardLineKey: "o.sample",
            specialty: .eyeCare,
            specialtyBadgeTitle: "Eye Care Specialist",
            specialtyTips: [
                SpecialtyTip(id: "t1", category: "A", text: "Gentle Tier 1", factKey: "f1", tone: .gentle, minMasteryTier: 1),
                SpecialtyTip(id: "t2", category: "B", text: "Cheeky Tier 3", factKey: "f2", tone: .cheeky, minMasteryTier: 3)
            ],
            lines: [DialogueLine(id: "o.sample", situation: .sampleCard, text: "Field note", rarity: .common, tone: .gentle)],
            scenes: []
        )

        let engine = DialogueEngine(defaults: makeIsolatedDefaults(), bankProvider: provider)
        let day = makeDate(hour: 15)

        let offCtx = DialogueContext(character: .ollie, date: day, contextualCopyEnabled: false)
        #expect(engine.tipOfTheDay(for: .ollie, context: offCtx) == nil)

        let tier1Ctx = DialogueContext(character: .ollie, date: day, tone: .cheeky, masteryCounts: [.eyeCare: 2])
        let pickA = engine.tipOfTheDay(for: .ollie, context: tier1Ctx)
        let pickB = engine.tipOfTheDay(for: .ollie, context: tier1Ctx)
        #expect(pickA?.id == "t1")
        #expect(pickA == pickB)

        let tier3Gentle = DialogueContext(character: .ollie, date: day, tone: .gentle, masteryCounts: [.eyeCare: 25])
        #expect(engine.tipOfTheDay(for: .ollie, context: tier3Gentle)?.id == "t1")
    }

    @Test("Squad mode routes specialists for popups and PlannedBreaks while keeping home mascot when OFF")
    func squadModeRouting() {
        let engine = DialogueEngine(defaults: makeIsolatedDefaults(), bankProvider: MockBankProvider())
        let midday = makeDate(hour: 14)
        let midnight = makeDate(hour: 23)

        #expect(engine.resolvedPopupCharacter(forKind: "blink", homeCharacter: .koa, squadEnabled: false, date: midday) == .koa)
        #expect(engine.resolvedPopupCharacter(forKind: "blink", homeCharacter: .koa, squadEnabled: true, date: midday) == .ollie)
        #expect(engine.resolvedPopupCharacter(forKind: "water", homeCharacter: .ollie, squadEnabled: true, date: midday) == .barnaby)
        #expect(engine.resolvedPopupCharacter(forKind: "stretch", homeCharacter: .koa, squadEnabled: true, date: midday) == .pip)
        #expect(engine.resolvedPopupCharacter(forKind: "posture", homeCharacter: .pip, squadEnabled: true, date: midday) == .koa)
        #expect(engine.resolvedPopupCharacter(forKind: "breath", homeCharacter: .pip, squadEnabled: true, date: midday) == .koa)
        #expect(engine.resolvedPopupCharacter(forKind: "breath", homeCharacter: .pip, squadEnabled: true, date: midnight) == .finley)

        #expect(engine.resolvedCustomBreakCharacter(breakTitle: "Lunch Break", homeCharacter: .ollie, squadEnabled: false) == .ollie)
        #expect(engine.resolvedCustomBreakCharacter(breakTitle: "Lunch Break", homeCharacter: .ollie, squadEnabled: true) == .barnaby)
        #expect(engine.resolvedCustomBreakCharacter(breakTitle: "Dinner Break", homeCharacter: .ollie, squadEnabled: true) == .barnaby)
        #expect(engine.resolvedCustomBreakCharacter(breakTitle: "Gym", homeCharacter: .ollie, squadEnabled: true) == .pip)
        #expect(engine.resolvedCustomBreakCharacter(breakTitle: "Wind Down", homeCharacter: .ollie, squadEnabled: true) == .finley)
    }

    @Test("Wellness floating window frame stays strictly inside visible display bounds at edge positions")
    func wellnessWindowFrameClampsWithinVisibleBounds() {
        let screenRect = NSRect(x: 0, y: 0, width: 1440, height: 875)
        let cardSize = NSSize(width: WellnessReminderFloatingView.panelWidth, height: 156)

        for horizontal in [0.0, 0.05, 0.5, 0.95, 1.0] {
            for vertical in [0.0, 0.04, 0.5, 1.0] {
                let frame = WellnessManager.computeWindowFrame(
                    visibleFrame: screenRect,
                    windowSize: cardSize,
                    horizontalPosition: horizontal,
                    verticalPosition: vertical
                )
                #expect(frame.minX >= screenRect.minX)
                #expect(frame.maxX <= screenRect.maxX)
                #expect(frame.minY >= screenRect.minY)
                #expect(frame.maxY <= screenRect.maxY)
            }
        }
    }
}
