import AppKit
import SwiftUI
import Testing
@testable import Iris

@Suite("Now panel layout and accessibility")
struct NowPanelDesignTests {
    @Test("The timer, artwork and rows fit the native window exactly")
    func layout() {
        typealias Now = IrisDesign.Now
        typealias Space = IrisDesign.Space
        let rows = [Now.header, Now.readout, Now.track, Now.button, Now.summary]
        let gaps = [Space.small, Space.regular, Space.regular, Space.regular]
        let height = rows.reduce(0, +) + gaps.reduce(0, +) + 2 * Now.verticalInset
        #expect(gaps.allSatisfy { $0.truncatingRemainder(dividingBy: 8) == 0 })
        #expect(height == PanelLayout.size.height)
        #expect(PanelLayout.size == CGSize(width: 364, height: 322))
        let available = Now.panel.width - 2 * Space.regular
        #expect(available - Now.artworkWidth - Space.regular == 160)
        #expect(available - Now.snooze - Space.small == 176)
        #expect(Now.flightHeight == Now.readout + Space.regular + Now.track)
    }

    private func luminance(_ color: Color) throws -> CGFloat {
        let rgb = try #require(NSColor(color).usingColorSpace(.sRGB))
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent)
            + 0.0722 * linear(rgb.blueComponent)
    }

    private func contrast(_ a: Color, _ b: Color) throws -> CGFloat {
        let x = try luminance(a)
        let y = try luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    @Test("Each palette maintains contrast for text, controls and opaque backgrounds")
    func colors() throws {
        for theme in IrisColorTheme.allCases {
            for dark in [true, false] {
                let style = IrisDesign.Appearance(dark: dark, theme: theme, increasedContrast: false,
                                                  reduceTransparency: false, reduceMotion: false)
                #expect(try contrast(style.onAccent, style.accent) >= 4.5)
                // Sampled track over the opposite appearance's desktop.
                let track = Color(white: dark ? 0.42 : 0.58)
                #expect(try contrast(style.progressInk, track) >= 3)
                for base in [style.background, style.surface] {
                    for text in [style.primary, style.secondary, style.accent, style.success, style.warning] {
                        #expect(try contrast(text, base) >= 4.5)
                    }
                    #expect(try contrast(style.boundary, base) >= 3)
                }
            }
        }
    }

    @Test("Accessibility options work independently and together")
    func accessibility() {
        for high in [true, false] {
            for opaque in [true, false] {
                for still in [true, false] {
                    let style = IrisDesign.Appearance(dark: true, theme: .biophilicSage, increasedContrast: high,
                                                      reduceTransparency: opaque, reduceMotion: still)
                    #expect(style.opaque == (opaque || high))
                    #expect(style.interactive == !(opaque || high || still))
                    if opaque || high {
                        #expect(style.actionWash == style.accent)
                    }
                    #expect(style.lineWidth == (high ? 2 : 1))
                    if high {
                        #expect(style.secondary == style.primary)
                        #expect(style.controlBorder == style.primary)
                    }
                    for motion in [IrisDesign.Motion.press, IrisDesign.Motion.hover, IrisDesign.Motion.transition] {
                        #expect((style.motion(motion) == nil) == still)
                    }
                }
            }
        }
    }
}

@Suite("Paper Flight")
struct PaperFlightTests {
    @Test("Progress starts with an empty trail and stops at the last fold")
    func endpoints() {
        for value: CGFloat in [-1, 0, .nan] {
            let trail = PaperFlight.trail(value)
            #expect(trail.point == PaperFlight.start)
            #expect(trail.path.isEmpty)
        }
        for value: CGFloat in [1, 2] {
            let trail = PaperFlight.trail(value)
            #expect(trail.point == PaperFlight.end)
            #expect(trail.path == PaperFlight.route)
        }
    }

    @Test("The marker stays inside the timer row and follows the loop without jumping")
    func route() {
        let bounds = CGRect(x: 0, y: 0, width: IrisDesign.Now.panel.width - 2 * IrisDesign.Space.regular,
                            height: IrisDesign.Now.flightHeight)
        let radius = IrisDesign.Flight.marker
        var previous = PaperFlight.start
        for i in 1...200 {
            let tip = PaperFlight.trail(CGFloat(i) / 200).point
            #expect(bounds.insetBy(dx: radius, dy: radius).contains(tip))
            #expect(hypot(tip.x - previous.x, tip.y - previous.y) < 5)
            previous = tip
        }
    }
}
