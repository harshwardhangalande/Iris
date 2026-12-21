import Foundation
import ImageIO
import Testing
@testable import Iris

@Suite("Paper & Bloom break scenes")
struct BreakSceneTests {
    @Test("Dynamic uses local time and switches only on the five hour boundaries")
    func schedule() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 19800))
        let starts: [(Int, BreakScene)] = [(6, .daylight), (10, .water), (16, .flight), (19, .petal), (22, .lunar)]
        var previous = BreakScene.lunar
        for (hour, scene) in starts {
            let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: hour)))
            #expect(BreakScene.dynamic.resolved(at: date.addingTimeInterval(-1), calendar: calendar) == previous)
            #expect(BreakScene.dynamic.resolved(at: date, calendar: calendar) == scene)
            #expect(BreakScene.flight.resolved(at: date, calendar: calendar) == .flight)
            previous = scene
        }
    }

    @Test("All five plates decode from SwiftPM")
    func plates() throws {
        for scene in BreakScene.allCases where scene != .dynamic {
            let url = try #require(scene.artwork)
            let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
            let plate = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(plate.width > plate.height)
        }
    }

    @Test("New installs default to Flight Path, saving independent short and long choices")
    func preferenceRoundTrip() throws {
        let suite = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        AppSettings.prepareFirstRun(in: store)
        let initial = AppSettings(defaults: store)
        let now = Date()
        #expect(initial.scene(for: .shortBreak, at: now) == .flight)
        #expect(initial.scene(for: .longBreak, at: now) == .flight)
        initial.breakScene = .lunar
        initial.longScene = .petal
        initial.separateLongScene = true
        initial.sceneMotion = false
        let reload = AppSettings(defaults: store)
        #expect(reload.scene(for: .shortBreak, at: now) == .lunar)
        #expect(reload.scene(for: .longBreak, at: now) == .petal)
        #expect(reload.scene(for: .custom(duration: 900, title: "Lunch"), at: now) == .lunar)
        #expect(!reload.sceneMotion)
        reload.separateLongScene = false
        #expect(reload.scene(for: .longBreak, at: now) == .lunar)
        reload.separateLongScene = true
        #expect(reload.scene(for: .longBreak, at: now) == .petal)
    }

    @Test("Retired break style migrates once and preserves scene choices")
    func migrateSplitScreen() throws {
        let suite = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        store.set("splitScreen", forKey: "iris_breakStyle")
        store.set("lunar", forKey: "iris_breakScene")
        let settings = AppSettings(defaults: store)
        #expect(settings.breakStyle == BreakScene.style)
        #expect(settings.scene(for: .shortBreak, at: Date()) == .lunar)
        #expect(store.string(forKey: "iris_breakStyle") == BreakScene.style)
        settings.breakStyle = "liquidGlass"
        #expect(AppSettings(defaults: store).breakStyle == "liquidGlass")
    }

    @Test("Supported break styles survive setup", arguments: [BreakScene.style, "liquidGlass"])
    func preserve(_ style: String) throws {
        let suite = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        store.set(style, forKey: "iris_breakStyle")
        AppSettings.prepareFirstRun(in: store)
        let settings = AppSettings(defaults: store)
        #expect(settings.breakStyle == style)
        #expect(settings.scene(for: .longBreak, at: Date()) == (style == BreakScene.style ? .flight : nil))
    }
}
