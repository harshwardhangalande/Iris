import Foundation
import SwiftUI
import Testing
@testable import Iris

@Suite("Popover Now Tab Redesign, Ring Progress & Accessibility Tests")
struct PopoverRedesignTests {

    @Test("NextBreakRingPresentation computes fill progress clockwise from 0 to 1 safely")
    func ringProgressMath() {
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 1200, totalInterval: 1200) - 0.0) < 0.0001)
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 432, totalInterval: 1200) - 0.64) < 0.0001)
        #expect(abs(NextBreakRingPresentation.progress(timeRemaining: 0, totalInterval: 1200) - 1.0) < 0.0001)

        // Clamping guards for extended/snoozed or negative edge values
        #expect(NextBreakRingPresentation.progress(timeRemaining: 1500, totalInterval: 1200) == 0.0)
        #expect(NextBreakRingPresentation.progress(timeRemaining: -5, totalInterval: 1200) == 1.0)
        #expect(NextBreakRingPresentation.progress(timeRemaining: 0, totalInterval: 0) == 1.0)
    }

    @Test("Break type caption formats Short break, Long break, and Custom break durations cleanly")
    func breakTypeCaptionFormatting() {
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .shortBreak, shortBreakDuration: 20, longBreakDuration: 300) == "Short break · 20 s")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .longBreak, shortBreakDuration: 20, longBreakDuration: 300) == "Long break · 5 m")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .custom(duration: 90, title: "Stretch"), shortBreakDuration: 20, longBreakDuration: 300) == "Stretch · 1 m 30 s")
        #expect(NextBreakRingPresentation.breakTypeCaption(for: .shortBreak, shortBreakDuration: 60, longBreakDuration: 300) == "Short break · 1 m")
    }

    @Test("VoiceOver countdown label formats exact singular/plural minutes and seconds")
    func voiceOverCountdownFormatting() {
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 432, state: .working)
                == "Next break in 7 minutes 12 seconds"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 61, state: .working)
                == "Next break in 1 minute 1 second"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 1200, state: .working)
                == "Next break in 20 minutes"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 45, state: .working)
                == "Next break in 45 seconds"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 300, state: .paused(reason: "Meeting"))
                == "Paused: Meeting, 5 minutes remaining"
        )
        #expect(
            NextBreakRingPresentation.accessibleCountdownLabel(secondsRemaining: 180, state: .idle)
                == "Idle, 3 minutes remaining"
        )
    }

    @Test("IrisProgressRingView builds on macOS 13 baseline and initializes with theme tokens")
    func sharedProgressRingInitializesCleanly() {
        let ring = IrisProgressRingView(
            diameter: 126,
            lineWidth: 6.5,
            progress: 0.64,
            colors: [PlayfulColor.primary, PlayfulColor.skyBlue],
            trackColor: Color.white.opacity(0.14),
            glowColor: PlayfulColor.primary.opacity(0.2)
        )
        #expect(ring.diameter == 126)
        #expect(ring.lineWidth == 6.5)
        #expect(abs(ring.progress - 0.64) < 0.0001)
    }

    @Test("TimerManager snooze updates currentWorkInterval so ring fraction never overflows 1.0")
    func timerManagerCurrentWorkIntervalTracksSnooze() {
        let timer = TimerManager.shared
        let prevActive = timer.isWorkModeActive
        defer {
            if !prevActive && timer.isWorkModeActive {
                timer.stopWorkMode()
            }
        }

        timer.startWorkMode()
        let baseInterval = timer.currentWorkInterval
        #expect(baseInterval > 0)
        let didSnooze = timer.snoozeBreak(seconds: 300)
        if didSnooze {
            #expect(timer.currentWorkInterval >= baseInterval + 299)
            let progress = NextBreakRingPresentation.progress(
                timeRemaining: timer.timeRemaining,
                totalInterval: timer.currentWorkInterval
            )
            #expect(progress >= 0.0 && progress <= 1.0)
        }
    }
}
