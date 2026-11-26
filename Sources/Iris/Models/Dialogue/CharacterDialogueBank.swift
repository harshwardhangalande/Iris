import Foundation

/// Lazily loads per-character JSON dialogue banks and caches only the active mascot's table in memory.
public protocol DialogueBankProviding: AnyObject {
    func bank(for character: MascotCharacter) -> CharacterDialogueBank?
    func sampleLine(for character: MascotCharacter) -> String?
}

public final class DialogueBankLoader: DialogueBankProviding {
    public static let shared = DialogueBankLoader()

    private let lock = NSLock()
    private var cachedCharacter: MascotCharacter?
    private var cachedBank: CharacterDialogueBank?
    private var sampleQuoteCache: [MascotCharacter: String] = [:]

    public init() {}

    public func bank(for character: MascotCharacter) -> CharacterDialogueBank? {
        lock.lock()
        if cachedCharacter == character, let existing = cachedBank {
            lock.unlock()
            return existing
        }
        lock.unlock()

        guard let loaded = loadFromDisk(character: character) else {
            return nil
        }

        lock.lock()
        // Keep only the active character's full table cached in RAM
        cachedCharacter = character
        cachedBank = loaded
        if let cardLine = loaded.lines.first(where: { $0.id == loaded.sampleCardLineKey })
            ?? loaded.lines.first(where: { $0.situation == .sampleCard }) {
            sampleQuoteCache[character] = cardLine.text
        }
        lock.unlock()
        return loaded
    }

    public func sampleLine(for character: MascotCharacter) -> String? {
        lock.lock()
        if let quote = sampleQuoteCache[character] {
            lock.unlock()
            return quote
        }
        if cachedCharacter == character, let current = cachedBank {
            let found = current.lines.first(where: { $0.id == current.sampleCardLineKey })
                ?? current.lines.first(where: { $0.situation == .sampleCard })
            if let text = found?.text {
                sampleQuoteCache[character] = text
                lock.unlock()
                return text
            }
        }
        lock.unlock()

        // Read lightweight JSON only long enough to cache its single sample quote string
        guard let loaded = loadFromDisk(character: character) else {
            return nil
        }
        let found = loaded.lines.first(where: { $0.id == loaded.sampleCardLineKey })
            ?? loaded.lines.first(where: { $0.situation == .sampleCard })
        if let text = found?.text {
            lock.lock()
            sampleQuoteCache[character] = text
            lock.unlock()
        }
        return found?.text
    }

    public func evictCache() {
        lock.lock()
        cachedCharacter = nil
        cachedBank = nil
        sampleQuoteCache.removeAll()
        lock.unlock()
    }

    private func loadFromDisk(character: MascotCharacter) -> CharacterDialogueBank? {
        guard let url = resolveDialogueURL(for: character) else {
            return nil
        }
        guard let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(CharacterDialogueBank.self, from: data)
    }

    private func resolveDialogueURL(for character: MascotCharacter) -> URL? {
        let filename = character.rawValue

        if let resourceURL = Bundle.main.resourceURL {
            let mainCandidates = [
                resourceURL.appendingPathComponent("Dialogue/\(filename).json"),
                resourceURL.appendingPathComponent("Iris_Iris.bundle/Contents/Resources/Resources/Dialogue/\(filename).json"),
                resourceURL.appendingPathComponent("Iris_Iris.bundle/Contents/Resources/Dialogue/\(filename).json")
            ]
            for url in mainCandidates where FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        if let moduleURL = Bundle.module.url(forResource: filename, withExtension: "json", subdirectory: "Resources/Dialogue") {
            return moduleURL
        }
        if let moduleDirectURL = Bundle.module.url(forResource: filename, withExtension: "json", subdirectory: "Dialogue") {
            return moduleDirectURL
        }

        #if DEBUG
        let debugPaths = [
            "Sources/Iris/Resources/Dialogue/\(filename).json",
            "Resources/Dialogue/\(filename).json"
        ]
        for path in debugPaths {
            let url = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        #endif

        return nil
    }
}
