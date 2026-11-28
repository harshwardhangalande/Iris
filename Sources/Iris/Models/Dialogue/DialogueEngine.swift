import Foundation

/// Offline, zero-timer dialogue selection engine with persisted anti-repeat history,
/// opening-word deduplication, weighted rarity sampling, relationship gating, and mini-scenes.
public final class DialogueEngine {
    public static let shared = DialogueEngine()

    private let defaults: UserDefaults
    private let bankProvider: DialogueBankProviding
    private let lock = NSLock()

    private let recentIDsKey = "iris_dialogue_recent_ids_v1"
    private let lastOpeningWordKey = "iris_dialogue_last_word_v1"
    private let maxHistoryWindow = 10

    private var recentIDsByBucket: [String: [String]]
    private var lastOpeningWordByCharacter: [String: String]

    public init(
        defaults: UserDefaults = .standard,
        bankProvider: DialogueBankProviding = DialogueBankLoader.shared
    ) {
        self.defaults = defaults
        self.bankProvider = bankProvider
        self.recentIDsByBucket = (defaults.dictionary(forKey: recentIDsKey) as? [String: [String]]) ?? [:]
        self.lastOpeningWordByCharacter = (defaults.dictionary(forKey: lastOpeningWordKey) as? [String: String]) ?? [:]
    }

    // MARK: - Public Delivery API

    /// Resolves either a single spoken bubble or a rare 2-3 line mini-scene.
    /// Returns nil when Smart Pause or Chattiness silence rules decide the companion should stay quiet.
    public func deliver(
        situation: DialogueSituation,
        context: DialogueContext,
        forceSpeak: Bool = false,
        unitRandom: () -> Double = { Double.random(in: 0.0..<1.0) },
        weightedRandomIndex: (_ totalWeight: Int) -> Int = { total in Int.random(in: 0..<total) }
    ) -> DialogueDelivery? {
        // Hard silence during meetings or screen sharing, except right after a call ends
        if context.isSmartPauseActive && situation != .meetingEnded && !forceSpeak {
            return nil
        }

        // Plain neutral text path when user turns off witty microcopy
        if !context.contextualCopyEnabled {
            if let plain = neutralLine(for: situation, context: context) {
                return .line(id: "neutral.\(situation.rawValue)", text: plain, rarity: .common)
            }
            return nil
        }

        // Silence is a feature: respect Chattiness budget unless directly tapped or previewing
        if !forceSpeak {
            let threshold = context.chattiness.speakProbability(for: situation)
            if threshold <= 0.0 {
                return nil
            }
            if threshold < 1.0 && unitRandom() >= threshold {
                return nil
            }
        }

        guard let bank = bankProvider.bank(for: context.character) else {
            return neutralLine(for: situation, context: context)
                .map { .line(id: "fallback.\(situation.rawValue)", text: $0, rarity: .common) }
        }

        // Rare multi-line mini-scene (relationship Level 3+ only)
        if !bank.scenes.isEmpty && (situation == .tapPet || situation == .idleChatter || situation == .breakComplete) {
            let sceneCandidates = filterScenes(bank.scenes, situation: situation, context: context)
            if !sceneCandidates.isEmpty && unitRandom() < 0.12 {
                if let scene = selectScene(
                    from: sceneCandidates,
                    historyBucket: historyBucket(character: context.character, situation: situation),
                    characterKey: context.character.rawValue,
                    weightedRandomIndex: weightedRandomIndex
                ) {
                    let formattedSteps = scene.steps.map { step in
                        DialogueSceneStep(
                            text: formatTokens(step.text, context: context),
                            emote: step.emote,
                            actionKind: step.actionKind,
                            delaySeconds: step.delaySeconds
                        )
                    }
                    return .scene(id: scene.id, steps: formattedSteps)
                }
            }
        }

        let eligibleLines = filterLines(bank.lines, situation: situation, context: context)
        guard !eligibleLines.isEmpty else {
            // Fall back smoothly when a character pilot isn't authored yet
            return neutralLine(for: situation, context: context)
                .map { .line(id: "fallback.\(situation.rawValue)", text: $0, rarity: .common) }
        }

        guard let chosen = selectLine(
            from: eligibleLines,
            historyBucket: historyBucket(character: context.character, situation: situation),
            characterKey: context.character.rawValue,
            weightedRandomIndex: weightedRandomIndex
        ) else {
            return nil
        }

        let filled = formatTokens(chosen.text, context: context)
        return .line(id: chosen.id, text: filled, rarity: chosen.rarity)
    }

    public func deliverLine(
        situation: DialogueSituation,
        context: DialogueContext,
        forceSpeak: Bool = false
    ) -> String? {
        guard let delivery = deliver(situation: situation, context: context, forceSpeak: forceSpeak) else {
            return nil
        }
        return delivery.primaryText
    }

    public func sampleQuote(for character: MascotCharacter) -> String? {
        bankProvider.sampleLine(for: character)
    }

    public func hasDialogueBank(for character: MascotCharacter) -> Bool {
        guard let bank = bankProvider.bank(for: character) else { return false }
        return !bank.lines.isEmpty
    }

    // MARK: - Solo vs. Squad Routing & Daily Specialty Tip

    public func resolvedPopupCharacter(
        forKind kind: String,
        homeCharacter: MascotCharacter,
        squadEnabled: Bool,
        date: Date = Date()
    ) -> MascotCharacter {
        guard squadEnabled else { return homeCharacter }
        return SpecialtyDomain.forPopupKind(kind, date: date).specialist
    }

    public func resolvedCustomBreakCharacter(
        breakTitle: String,
        homeCharacter: MascotCharacter,
        squadEnabled: Bool
    ) -> MascotCharacter {
        guard squadEnabled else { return homeCharacter }
        return PlannedBreakSpecialtyMatcher.domain(forPlannedBreakTitle: breakTitle)?.specialist ?? homeCharacter
    }

    /// Deterministic daily tip for the character's specialty (zero background timers; stable per calendar day).
    public func tipOfTheDay(
        for character: MascotCharacter,
        context: DialogueContext
    ) -> SpecialtyTip? {
        guard context.contextualCopyEnabled else { return nil }
        guard let bank = bankProvider.bank(for: character),
              let tips = bank.specialtyTips,
              !tips.isEmpty else {
            return nil
        }
        let tier = context.masteryTier(for: character.specialty)
        let eligible = tips.filter {
            context.tone.allows($0.tone) && $0.minMasteryTier <= tier
        }
        let pool = eligible.isEmpty ? tips.filter { $0.minMasteryTier <= 1 } : eligible
        guard !pool.isEmpty else { return nil }

        let dayKey = POSIXDateFormatters.yyyyMMdd.string(from: context.date)
        let seedString = "\(dayKey).\(character.rawValue).\(tier)"
        var hash: UInt64 = 14695981039346656037
        for byte in seedString.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        let idx = Int(hash % UInt64(pool.count))
        return pool[idx]
    }

    // MARK: - Condition Filtering

    public func filterLines(
        _ lines: [DialogueLine],
        situation: DialogueSituation,
        context: DialogueContext
    ) -> [DialogueLine] {
        lines.filter { line in
            guard line.situation == situation else { return false }
            guard context.tone.allows(line.tone) else { return false }
            if let conditions = line.conditions, !conditions.matches(context: context) {
                return false
            }
            return true
        }
    }

    public func filterScenes(
        _ scenes: [DialogueScene],
        situation: DialogueSituation,
        context: DialogueContext
    ) -> [DialogueScene] {
        scenes.filter { scene in
            guard scene.situation == situation else { return false }
            guard context.tone.allows(scene.tone) else { return false }
            if let conditions = scene.conditions, !conditions.matches(context: context) {
                return false
            }
            return true
        }
    }

    // MARK: - Anti-Repeat + Opening-Word + Rarity Selection

    private func selectLine(
        from eligible: [DialogueLine],
        historyBucket: String,
        characterKey: String,
        weightedRandomIndex: (Int) -> Int
    ) -> DialogueLine? {
        lock.lock()
        let recent = recentIDsByBucket[historyBucket] ?? []
        let lastWord = lastOpeningWordByCharacter[characterKey]
        lock.unlock()

        let recentSet = Set(recent)
        var candidates = eligible.filter { !recentSet.contains($0.id) }
        if candidates.isEmpty {
            // Keep at least immediate previous item excluded if window exceeded eligible size
            let lastOnly = recent.last
            candidates = eligible.filter { $0.id != lastOnly }
            if candidates.isEmpty {
                candidates = eligible
            }
        }

        if let lastWord {
            let distinctOpening = candidates.filter { normalizedOpeningWord($0.text) != lastWord }
            if !distinctOpening.isEmpty {
                candidates = distinctOpening
            }
        }

        let picked = pickWeighted(from: candidates, weightedRandomIndex: weightedRandomIndex) { $0.rarity.weight }
        if let picked {
            recordUsage(
                id: picked.id,
                text: picked.text,
                historyBucket: historyBucket,
                characterKey: characterKey,
                poolCount: eligible.count
            )
        }
        return picked
    }

    private func selectScene(
        from eligible: [DialogueScene],
        historyBucket: String,
        characterKey: String,
        weightedRandomIndex: (Int) -> Int
    ) -> DialogueScene? {
        lock.lock()
        let recentSet = Set(recentIDsByBucket[historyBucket] ?? [])
        let lastWord = lastOpeningWordByCharacter[characterKey]
        lock.unlock()

        var candidates = eligible.filter { !recentSet.contains($0.id) }
        if candidates.isEmpty { candidates = eligible }

        if let lastWord {
            let distinctOpening = candidates.filter {
                guard let first = $0.steps.first?.text else { return true }
                return normalizedOpeningWord(first) != lastWord
            }
            if !distinctOpening.isEmpty {
                candidates = distinctOpening
            }
        }

        let picked = pickWeighted(from: candidates, weightedRandomIndex: weightedRandomIndex) { $0.rarity.weight }
        if let picked, let firstText = picked.steps.first?.text {
            recordUsage(
                id: picked.id,
                text: firstText,
                historyBucket: historyBucket,
                characterKey: characterKey,
                poolCount: max(2, eligible.count)
            )
        }
        return picked
    }

    private func pickWeighted<T>(
        from items: [T],
        weightedRandomIndex: (Int) -> Int,
        weight: (T) -> Int
    ) -> T? {
        guard !items.isEmpty else { return nil }
        let weights = items.map { max(1, weight($0)) }
        let total = weights.reduce(0, +)
        guard total > 0 else { return items.first }

        let target = max(0, min(total - 1, weightedRandomIndex(total)))
        var running = 0
        for (item, w) in zip(items, weights) {
            running += w
            if target < running {
                return item
            }
        }
        return items.last
    }

    private func recordUsage(
        id: String,
        text: String,
        historyBucket: String,
        characterKey: String,
        poolCount: Int
    ) {
        let cap = max(1, min(maxHistoryWindow, poolCount - 1))
        let opening = normalizedOpeningWord(text)

        lock.lock()
        var list = recentIDsByBucket[historyBucket] ?? []
        list.removeAll { $0 == id }
        list.append(id)
        if list.count > cap {
            list.removeFirst(list.count - cap)
        }
        recentIDsByBucket[historyBucket] = list

        if !opening.isEmpty {
            lastOpeningWordByCharacter[characterKey] = opening
        }

        let idsSnapshot = recentIDsByBucket
        let wordsSnapshot = lastOpeningWordByCharacter
        lock.unlock()

        defaults.set(idsSnapshot, forKey: recentIDsKey)
        defaults.set(wordsSnapshot, forKey: lastOpeningWordKey)
    }

    public func resetHistory() {
        lock.lock()
        recentIDsByBucket.removeAll()
        lastOpeningWordByCharacter.removeAll()
        lock.unlock()
        defaults.removeObject(forKey: recentIDsKey)
        defaults.removeObject(forKey: lastOpeningWordKey)
    }

    // MARK: - Token Interpolation & Normalization

    public func formatTokens(_ template: String, context: DialogueContext) -> String {
        template
            .replacingOccurrences(of: "{streak}", with: "\(context.streakDays)")
            .replacingOccurrences(of: "{breaksToday}", with: "\(context.breaksToday)")
            .replacingOccurrences(of: "{goal}", with: "\(context.dailyGoal)")
            .replacingOccurrences(of: "{totalRests}", with: "\(context.totalRests)")
            .replacingOccurrences(of: "{continuousMins}", with: "\(context.continuousWorkMinutes)")
            .replacingOccurrences(of: "{daysAway}", with: "\(context.daysSinceLastOpen)")
            .replacingOccurrences(of: "{mascot}", with: context.character.name)
    }

    public func normalizedOpeningWord(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let token = trimmed.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        return token
            .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            .lowercased()
    }

    private func historyBucket(character: MascotCharacter, situation: DialogueSituation) -> String {
        "\(character.rawValue).\(situation.rawValue)"
    }

    // MARK: - Neutral Fallback (Microcopy OFF or Authoring Gap)

    public func neutralLine(for situation: DialogueSituation, context: DialogueContext) -> String? {
        switch situation {
        case .wellnessWater: return "Drink some water"
        case .wellnessPosture: return "Relax your shoulders"
        case .wellnessBlink: return "Blink your eyes"
        case .wellnessStretch: return "Stand and stretch"
        case .wellnessBreath: return "Take a deep breath"
        case .breakStart: return "Look at an object at least 20 feet away to relax your eyes."
        case .breakComplete: return "Rest complete."
        case .goalHit: return "Daily goal complete (\(context.breaksToday)/\(context.dailyGoal))."
        case .streakMilestone: return "\(context.streakDays)-day rest streak reached."
        case .restShieldUsed: return "Rest Shield saved your \(context.streakDays)-day streak."
        case .meetingEnded: return "\(context.character.name) waited quietly until your call ended."
        case .tapPet: return "\(context.breaksToday) of \(context.dailyGoal) breaks completed today."
        case .breakSkipped, .breakSnoozed, .firstBreakOfDay, .longContinuousWork, .lateNight, .returnAfterAbsence, .idleChatter:
            return nil
        case .sampleCard:
            return nil
        }
    }
}
