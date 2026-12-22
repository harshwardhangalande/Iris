import Foundation
import Testing
@testable import Iris

@Suite("Flight Path warnings")
struct BreakApproachTests {
    @Test("Default, saved placement and migration preserve existing opt-out and timing")
    func preferences() throws {
        let name = "FlightTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let fresh = AppSettings(defaults: defaults)
        #expect(fresh.breakApproach == .edge)
        #expect(fresh.screenEdgeGlowEnabled)
        #expect(fresh.screenEdgeGlowLeadTime == 30)
        defaults.set(false, forKey: "iris_screenEdgeGlowEnabled")
        defaults.set(45, forKey: "iris_screenEdgeGlowLeadTime")
        defaults.set("unknown", forKey: "iris_breakApproach")
        let existing = AppSettings(defaults: defaults)
        #expect(existing.breakApproach == .edge)
        #expect(!existing.screenEdgeGlowEnabled)
        #expect(existing.screenEdgeGlowLeadTime == 45)
        for style in BreakApproach.allCases {
            existing.breakApproach = style
            #expect(AppSettings(defaults: defaults).breakApproach == style)
            let hits = SettingsSearchIndex.flattenedItems(from: SettingsSearchIndex.searchGroups(query: style.title))
            #expect(hits.contains { $0.id == "screenBreaks.approach" })
        }
    }

    @Test("Only active work inside the warning period draws a trail")
    func eligibility() {
        for state in [AppState.idle, .paused(reason: "Call"), .inBreak(.shortBreak)] {
            #expect(FlightReading.live(enabled: true, state: state, remaining: 5, lead: 30) == nil)
        }
        #expect(FlightReading.live(enabled: false, state: .working, remaining: 2, lead: 5) == nil)
        for remaining in [-1.0, 0, 30.1, 305] {
            #expect(FlightReading.live(enabled: true, state: .working, remaining: remaining, lead: 30) == nil)
        }
        #expect(FlightReading.live(enabled: true, state: .working, remaining: 30, lead: 30)?.progress == 0)
    }

    @Test("The capsule retracts between its entrance and the last ten seconds")
    func timing() {
        let first = FlightReading(remaining: 30, duration: 30)
        #expect(first.expanded)
        #expect(!first.showsCursor)
        let middle = FlightReading(remaining: 15, duration: 30)
        #expect(middle.progress == 0.5)
        #expect(!middle.expanded)
        #expect(middle.interpolated(by: 20).seconds == 15)
        let last = FlightReading(remaining: 10, duration: 30)
        #expect(last.showsCursor && last.expanded)
        #expect(FlightReading(remaining: 1, duration: 5).interpolated(by: 1).seconds == 1)
    }

    @Test("The trail uses the full display width and its actual bottom on offset monitors")
    func edgePlacement() {
        for screen in [CGRect(x: 0, y: 0, width: 1440, height: 900),
                       CGRect(x: -1920, y: -180, width: 1920, height: 1080),
                       CGRect(x: 250, y: 900, width: 1280, height: 720)] {
            let edge = FlightReading.edgeFrame(display: screen)
            #expect(edge.minY == screen.minY)
            #expect(edge.minX == screen.minX)
            #expect(edge.maxX == screen.maxX)
            #expect(edge.height == IrisDesign.Approach.edgeHeight)
        }
    }

    @Test("Cursor countdown avoids the bottom controls and stays on secondary screens")
    func placement() {
        let size = IrisDesign.Approach.cursor
        for bounds in [CGRect(x: -1440, y: 90, width: 1440, height: 820),
                       CGRect(x: 0, y: 0, width: 1024, height: 700)] {
            for x in [bounds.minX, bounds.midX, bounds.maxX] {
                for y in [bounds.minY, bounds.minY + 20, bounds.midY, bounds.maxY] {
                    let pointer = CGPoint(x: x, y: y)
                    let origin = FlightReading.cursorOrigin(pointer: pointer, size: size, bounds: bounds)
                    let frame = CGRect(origin: origin, size: size)
                    #expect(bounds.contains(frame))
                    #expect(!frame.contains(pointer))
                    if y <= bounds.minY + 20 { #expect(origin.y >= bounds.minY + 22) }
                }
            }
        }
    }
}
