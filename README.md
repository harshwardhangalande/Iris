# Iris for macOS

Iris is a free, open-source break timer that lives in the Mac menu bar. See how long you have until the next break, take it early or give yourself five more minutes. Your schedule and history stay on your Mac.

[Latest release](https://github.com/harshwardhangalande/Iris/releases/latest) · [Website](https://harshwardhangalande.github.io/Iris/) · [Build from source](#build-from-source) · [MIT license](LICENSE)

<p align="center">
  <img src="docs/screenshots/popover_now.png" width="46%" alt="Dark Now panel with a compact toolbar and a peach and violet paper crane above a looping timer trail">
  <img src="docs/screenshots/popover_light.png" width="46%" alt="Light Now panel with pill-shaped Take a break and Snooze 5m buttons">
</p>

## Rose Glass in Iris 3.4.0

Five animated orbs give each wellness reminder a distinct cue. Open **Settings → Wellness Reminders → Rose Glass** to preview them and choose a Rose or Coral glow. Your schedules and confirmation preferences carry over.

The peach and violet folds of the Paper Flight crane echo the petals of the Moonlit iris. A dot follows the curved trail beneath the crane as your next break approaches. Open **Stats** to see the iris bloom as you complete habits. The same crane unfolds on the full-screen break countdown, with five scenes to choose from.

The screenshots use sample activity. [Read the release notes](https://github.com/harshwardhangalande/Iris/releases/tag/v3.4.0) for installation details.

## Get started

[Download Iris 3.4.0 for Apple silicon](https://github.com/harshwardhangalande/Iris/releases/download/v3.4.0/Iris-v3.4.0.dmg), open the disk image and drag Iris to Applications. Open Iris and look for the eye in the menu bar. The downloadable build requires Apple silicon and macOS 13 or later. It is ad hoc signed and has not been notarized by Apple.

If you use Homebrew, the project also has a cask.

```sh
brew install --cask harshwardhangalande/iris/iris
```

The welcome tour lets you choose a theme, try a five-second break and decide how easy it should be to skip. You can return to it in **Settings → About**.

## Highlights

- **One glance at the timer.** Click the eye in the menu bar to see the countdown and your progress along the flight path. Choose **Take a break** or **Snooze 5m**. The toolbar groups Settings and the **…** menu in the top right.
- **Iris in Bloom.** Open **Stats** to watch the peach-tipped Moonlit iris unfold over your first eight daily habits. Select the flower for a score breakdown or use the calendar to revisit a day.
- **Two full-screen styles.** Choose Paper & Bloom for five illustrated scenes and Dynamic mode, or Apple Liquid Glass for ambient backgrounds.
- **Flight Path warnings.** A small crane follows the very bottom of your display, even with the Dock visible. It fades when your pointer approaches. Choose from four placements and preview them in Settings.
- **Rose Glass reminders.** Each of the five habits has its own animated orb. Click the orb to see the reminder and confirm it.
- **A quiet first run.** New installs start without fixed appointments, extra wellness reminders, playback control or automatic output muting. Add what you need later. Existing saved preferences and schedules are retained.
- **Breaks that fit your day.** Start with a 20-second rest every 20 minutes. Set a separate interval and duration for long breaks, or add a specific time and weekdays for lunch.
- **Searchable Settings.** Open the gear and press **⌘F** to find a control across nine sections. The sidebar follows your theme, and grouped controls stay on a solid background.
- **Fewer background checks.** The timer samples activity while running. A stopped timer with no appointments has no recurring idle or schedule checks. Closing Sounds stops the live playback indicator.
- **Accessible controls.** VoiceOver reads the countdown and break details together. Now and Stats follow light and dark appearances. Reduce Motion turns off progress and button animations. Reduce Transparency gives the panel a solid background.

## The Now panel

Sage, Indigo and Matcha use the same layout. On macOS 26 and later, Now and Stats use frosted Liquid Glass with a fine outline. The tint extends to the corners so background text stays soft across the whole panel. The trail follows the timer, including snoozes. For daily goals up to 12, each completed break fills one dot beside the count. Larger goals use a compact icon. Long appointment names can use the full width of the timer. Click **Stats** to open Stats.

## Break Approach

Open **Settings → Screen Breaks → Break Approach**. Choose when to show Flight Path, from 5 seconds to 2 minutes before a break. The default is 30 seconds. **Preview** plays an eight-second demonstration even when automatic warnings are off. Existing warning preferences carry over.

| Placement | What you see |
| --- | --- |
| Ultra-thin edge (default) | A miniature crane on a narrow trail. Move your pointer near the bottom edge to hide it. |
| Menu bar | The trail temporarily replaces the Iris eye in the menu bar. Click it to open Iris as usual. |
| Floating capsule | A top-centre capsule folds down to a crane and opens for the final countdown. |
| Adaptive Flight Path | A trail at the same screen edge and a countdown beside your pointer for the last ten seconds. |

[<img src="docs/screenshots/flight_path.png" width="530" alt="Comparison of the menu bar, floating capsule, pointer countdown and default trail over a sample editor status bar">](docs/screenshots/flight_path.png)

The comparison shows all four placements together. Iris uses one at a time. The edge and floating warnings let clicks through to the app underneath.

## Wellness reminders

Blink closes twice. Water drops and sends out two ripples. Posture rises from below, Stretch reaches out and up, and Breathe gently expands and settles. With Reduce Motion on, the orbs fade in and out in place.

In **Settings → Wellness Reminders → Rose Glass**, choose a Rose or Coral glow. Preview a single habit or **All 5 Orbs** before enabling a schedule. Adjust the size, position and duration to suit your workspace. Click an orb to reveal its message and checkmark. Enable **Hold to confirm** if you prefer a deliberate press.

[<img src="docs/screenshots/wellness_reminders.png" width="574" alt="Rose Glass orbs for blinking, drinking water, posture, stretching and breathing">](docs/screenshots/wellness_reminders.png)

## Breaks and reminders

![Flight Path with a paper crane above a curved trail, an 18-second countdown and glass controls](docs/screenshots/break_overlay.jpg)

Open **Settings → Screen Breaks → Customize Break Screen → Break style → Paper & Bloom**. Hover over a thumbnail to see it in the larger banner. Click to save it, then choose **Preview 5s** to see it full screen. Press Escape to return early. This preview leaves your timer, history and score alone.

[<img src="docs/screenshots/break_scenes.png" width="540" alt="Settings showing all five Paper and Bloom scenes and the Dynamic option">](docs/screenshots/break_scenes.png)

New installations start with **Flight Path**. On upgrade, Iris preserves Apple Liquid Glass and Paper & Bloom selections. Older split layouts move to Paper & Bloom with your saved scene, or Flight Path by default. Turn off **Use the same scene for all breaks** to choose separately for **Short & custom** and **Long breaks**. You can turn off scene animation or the breathing guide independently. On multiple displays, the main screen has the controls and the others show the countdown.

**Dynamic** chooses one scene at the start of a break, using the Mac’s local clock. Every display keeps that scene until the break ends.

| Starting at | Scene |
| --- | --- |
| 6 am | Daylight Folds |
| 10 am | Still Water |
| 4 pm | Flight Path |
| 7 pm | Petal Drift |
| 10 pm | Lunar Thread |

| Mode | During a break |
| --- | --- |
| Gentle | Press Escape or click Skip. |
| Firm | Skip unlocks after three seconds. Choose what double Escape does in Settings. |
| Strict | Ordinary skip and snooze controls are disabled. |

**⌘⇧Esc** exits a break in every mode. A five-minute snooze during work adds five minutes to the remaining interval. During a running timer’s break, it retries that break in five minutes. An independent appointment with the timer off stays independent.

<p align="center">
  <img src="docs/screenshots/settings_edit_clean.png" width="47%" alt="Screen Breaks settings for short and long intervals, mode and warnings">
  <img src="docs/screenshots/planned_breaks_editor.png" width="47%" alt="A lunch break scheduled at 13:00 on weekdays">
</p>

In **Settings → Screen Breaks**, set separate intervals and rest times for short and long breaks. Open **Customize break screen** for the background and preview.

**Planned Breaks** run on selected days, even when the recurring timer is stopped. Pausing the timer pauses appointments too. Choose at least one weekday and enter a 24-hour time such as `9:05` or `13:00`.

**Smart Pause** can use microphone activity and the frontmost meeting or capture app. It may pause before sharing starts and may miss a call in another app. For a predictable pause, choose **… → Pause timer** for 15, 30 or 60 minutes, or until you resume.

**Wellness Reminders** lets you turn on prompts for water, blinking, posture, stretching and breathing individually. **Sounds** lets you preview the original chimes and try haptics on compatible Force Touch hardware.

<p align="center">
  <img src="docs/screenshots/mockup_smart_pause.jpg" width="47%" alt="Smart Pause and optional media controls">
  <img src="docs/screenshots/haptics_settings.png" width="47%" alt="Sound, volume and Force Touch haptic controls">
</p>

## Your activity

<img src="docs/screenshots/popover_stats.png" width="374" alt="Stats with three Moonlit irises in full bloom beside the screen score and eight completed habits">

Click the daily count or **Stats** in the timer. A soft lavender glow grows brighter as you complete habits. The first habit lifts the leaves. The central bud opens over the next four habits, then the two smaller irises bloom in turn. At eight, dew and stars catch the light. The count beneath it shows your progress toward eight. Click the flower or **Screen score** to see how breaks and habits affect your score. Choose a daily summary, seven-day trend, activity legend or minimal layout in **Settings → General**.

Open the calendar in the toolbar to see monthly totals and choose a day. **Detailed reports** opens the full report in Settings. Choose **… → Identity ranks** to see your progress across all recorded breaks and habits. You can reset today or all history after confirming.

## FAQ

**What happens to my existing reminders?** Iris 3.4.0 uses Rose Glass for all five habits. It keeps your schedules and confirmation preference. You can [preview an orb in Settings](docs/screenshots/wellness_settings.png).

**Where does the trail appear when the Dock is visible?** Ultra-thin edge and Adaptive Flight Path both follow the physical bottom of the display. Move your pointer down to hide the trail. Clicks pass through to the Dock.

**Can I keep the bottom of my editor clear?** Choose **Menu bar** in Break Approach. To turn off advance warnings, uncheck **Show Flight Path before a break**. The break timer keeps running.

**Can I turn off the glass in Settings?** Yes. In macOS System Settings, open **Accessibility → Display** and turn on **Reduce transparency**. Iris switches to a solid popover and sidebar and turns off the lavender glow behind the artwork. **Increase contrast** also strengthens the group outlines.

**What happens after eight habits?** The Moonlit bouquet stays open for the rest of the day. The animation stops once the petals settle. Iris keeps recording additional habits in your history. The arrows let you revisit any day's flower. Reduce Motion shows each stage immediately.

**Where are the new scenes?** Open **Customize Break Screen** and select **Paper & Bloom** under **Break style**. Select **Apple Liquid Glass** to return to ambient backgrounds.

**Why is my screen score blank?** Iris shows a score after 15 minutes of tracked work or a break event. The score reflects your recorded breaks and habits. It stays on your Mac.

**Why do I see a straight line instead of the crane?** Increase Contrast switches to a simple progress bar and strengthens the outlines. Reduce Motion keeps the crane still while the progress marker updates. A long break name or pause message can also use the space. Your full-screen break background stays the same.

**How do I follow the 20-20-20 routine?** Every 20 minutes, spend 20 seconds looking at something about 20 feet away. Adjust the intervals to suit your routine.

**Why is the countdown paused?** The timer accounts for idle time, display sleep and Smart Pause. A manual timed pause shows its resume time. Use **Resume timer** to end a manual pause early.

**Can I use Iris offline?** Yes. The timer, settings and daily history work without an account. Links to releases, documentation and community pages open in your browser.

**Where can I pause or stop the timer?** Open **…** beside the gear in the Now toolbar for pause, skip, stop and history controls. The gear opens Settings, where **⌘F** finds a specific option.

## Build from source

Use macOS 13 or later with a Swift 6 toolchain that includes Swift Testing and the macOS SDK. The app uses SwiftUI, AppKit and Swift Package Manager with no external package dependencies.

Build with Swift 6.2 or later and the macOS 26 SDK or later to enable interactive Liquid Glass controls on supported Macs. The same build enables glass in the Settings sidebar, primary actions and Rose Glass reminders. Earlier toolchains and macOS versions use a blur material for panels, reminders and the Settings sidebar, with solid action controls.

```sh
git clone https://github.com/harshwardhangalande/Iris.git
cd Iris
swift test
./bundle.sh --dev
open ".build/Iris.noindex/Iris Dev.app"
```

Development builds replace the same copy in `.build/Iris.noindex/`, outside Spotlight search. Iris Dev has a separate bundle identifier, an ad hoc signature by default and login registration disabled. SwiftUI draws the [Paper Flight artwork](Sources/Iris/Views/PaperFlight.swift) directly, including the miniature warning crane. After building, use **Screen Breaks → Break Approach → Preview** to check both edge styles with the Dock visible. Swift Package Manager bundles the five backgrounds from `Sources/Iris/Resources/Scenes` and the 29 Moonlit layers from `Sources/Iris/Resources/Bloom`. Iris adds warm highlights when it loads the petals, so the build needs no extra artwork tools. The packaging script verifies the signature and checks all five scene backgrounds, Bloom artwork, sounds and onboarding files against the source assets.

Run `./bundle.sh` to install the release at `/Applications/Iris.app`. This requires write access to Applications. The script replaces the verified app in one step and reopens it if it was running. Use `CI=true ./bundle.sh` to package the release in `.build/Iris.noindex/` without installing it, or `swift build -c release` to check only the optimized executable.

You can supply `CODESIGN_IDENTITY` for signing. Public distribution also needs its own signing and release checks. The original sounds are reproducible with [the sound generator](scripts/generate_iris_sounds.py).

## Contributing

Read the [contribution guide](CONTRIBUTING.md), [report an issue](https://github.com/harshwardhangalande/Iris/issues) or [support development](https://buymeacoffee.com/harshwardhangalande). Iris is available under the [MIT license](LICENSE).
