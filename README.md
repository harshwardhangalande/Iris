# Iris for macOS

Iris is a free, open-source break timer that lives in the Mac menu bar. See how long you have until the next break, take it early or give yourself five more minutes. Your schedule and history stay on your Mac.

[Latest release](https://github.com/harshwardhangalande/Iris/releases/latest) · [Website](https://harshwardhangalande.github.io/Iris/) · [Build from source](#build-from-source) · [MIT license](LICENSE)

<p align="center">
  <img src="docs/screenshots/popover_now.png" width="46%" alt="Dark Now panel with a compact toolbar and an iridescent hummingbird beside the countdown">
  <img src="docs/screenshots/popover_light.png" width="46%" alt="Light Now panel with pill-shaped Take a break and Snooze 5m buttons">
</p>

## What’s new in Iris 3.2.0

The countdown now sits beside a hummingbird on a clear glass panel. Open **Today** to see the Moonlit iris bloom as you complete habits. Search Settings to jump straight to a reminder, sound or break schedule.

The screenshots use sample activity. [Read the release notes](https://github.com/harshwardhangalande/Iris/releases/tag/v3.2.0) for installation details.

## Get started

Download Iris from [GitHub Releases](https://github.com/harshwardhangalande/Iris/releases/latest), open the disk image and drag Iris to Applications. Open Iris and look for the eye in the menu bar. The downloadable build requires Apple silicon and macOS 13 or later. It is ad hoc signed and has not been notarized by Apple.

If you use Homebrew, the project also has a cask.

```sh
brew install --cask harshwardhangalande/iris/iris
```

The welcome tour lets you choose a theme, try a five-second break and decide how easy it should be to skip. You can return to it in **Settings → About**.

## Highlights

- **One glance at the timer.** Click the eye in the menu bar to see the countdown beside Sunbird, a hummingbird with violet and jade wings. Choose **Take a break** or **Snooze 5m**. The toolbar groups Settings and the **…** menu in the top right.
- **Iris in Bloom.** Open **Today** to watch the Moonlit iris unfold over your first eight daily habits. Select the flower for a score breakdown or use the calendar to revisit a day.
- **A quiet first run.** New installs start without fixed appointments, extra wellness reminders, playback control or automatic output muting. Add what you need later. Existing saved preferences and schedules are retained.
- **Breaks that fit your day.** Start with a 20-second rest every 20 minutes. Set a separate interval and duration for long breaks, or add a specific time and weekdays for lunch.
- **Searchable Settings.** Open the gear and press **⌘F** to find a control across nine sections. The sidebar follows your theme, and grouped controls stay on a solid background.
- **Fewer background checks.** The timer samples activity while running. A stopped timer with no appointments has no recurring idle or schedule checks. Closing Sounds stops the live playback indicator.
- **Accessible controls.** VoiceOver reads the countdown and break details together. Now and Stats follow light and dark appearances. Reduce Motion turns off progress and button animations. Reduce Transparency gives the panel a solid background.

## The Now panel

Sage, Indigo and Matcha use the same layout. On macOS 26 and later, Now and Stats keep the desktop in focus through a tinted centre. Clear Liquid Glass softens the curved edges and catches the light around the toolbar and Snooze button. The progress line fills as you work. Long appointment names can use the full width of the timer. Click **Today** to open Stats.

## Breaks and reminders

![Horizon break screen with a rest countdown and controls](docs/screenshots/break_overlay.jpg)

Choose **Settings → Screen Breaks → Customize break screen** to select a background. The Horizon scene is drawn in SwiftUI. You can also turn the breathing guide and advance warning on or off. On multiple displays, the main screen has the controls and the others show a countdown.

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

Click **Today** or **Stats** in the timer. The first habit lifts the leaves. The central bud opens over the next four habits, then the two smaller irises bloom in turn. At eight, dew and stars catch the light. The count beneath it shows your progress toward eight. Click the flower or **Screen score** to see how breaks and habits affect your score. Choose a daily summary, seven-day trend, activity legend or minimal layout in **Settings → General**.

Open the calendar in the toolbar to see monthly totals and choose a day. **Detailed reports** opens the full report in Settings. Choose **… → Identity ranks** to see your progress across all recorded breaks and habits. You can reset today or all history after confirming.

## FAQ

**Can I turn off the glass in Settings?** Yes. In macOS System Settings, open **Accessibility → Display** and turn on **Reduce transparency**. Iris switches to a solid popover and sidebar. **Increase contrast** also strengthens the group outlines.

**What happens after eight habits?** The Moonlit bouquet stays open for the rest of the day. The animation stops once the petals settle. Iris keeps recording additional habits in your history. The arrows let you revisit any day's flower. Reduce Motion shows each stage immediately.

**Why is my screen score blank?** Iris shows a score after 15 minutes of tracked work or a break event. The score reflects your recorded breaks and habits. It stays on your Mac.

**Why is the hummingbird missing beside my timer?** Increase Contrast hides the artwork and strengthens the outlines. A long break name or pause message can also use the space. Your full-screen break background stays the same.

**How do I follow the 20-20-20 routine?** Every 20 minutes, spend 20 seconds looking at something about 20 feet away. Adjust the intervals to suit your routine.

**Why is the countdown paused?** The timer accounts for idle time, display sleep and Smart Pause. A manual timed pause shows its resume time. Use **Resume timer** to end a manual pause early.

**Can I use Iris offline?** Yes. The timer, settings and daily history work without an account. Links to releases, documentation and community pages open in your browser.

**Where can I pause or stop the timer?** Open **…** beside the gear in the Now toolbar for pause, skip, stop and history controls. The gear opens Settings, where **⌘F** finds a specific option.

## Build from source

Use macOS 13 or later with a Swift 6 toolchain that includes Swift Testing and the macOS SDK. The app uses SwiftUI, AppKit and Swift Package Manager with no external package dependencies.

Build with Swift 6.2 or later and the macOS 26 SDK or later to enable interactive Liquid Glass controls on supported Macs. The same build enables glass in the Settings sidebar and primary actions. Earlier toolchains and macOS versions use a regular blur material for panels and the Settings sidebar, with solid action controls.

```sh
git clone https://github.com/harshwardhangalande/Iris.git
cd Iris
swift test
./bundle.sh --dev
open ".build/Iris.noindex/Iris Dev.app"
```

Development builds replace the same copy in `.build/Iris.noindex/`, outside Spotlight search. Iris Dev has a separate bundle identifier, an ad hoc signature by default and login registration disabled. Swift Package Manager bundles the transparent Sunbird PNG and the 29 transparent Moonlit layers from `Sources/Iris/Resources/Bloom`. The editable [Sunbird vector](Resources/Artwork/Sunbird.svg) is included with the source. The packaging script verifies the signature and checks the bundled artwork, sounds and onboarding files against the source assets.

Run `./bundle.sh` to install the release at `/Applications/Iris.app`. This requires write access to Applications. The script replaces the verified app in one step and reopens it if it was running. Use `CI=true ./bundle.sh` to package the release in `.build/Iris.noindex/` without installing it, or `swift build -c release` to check only the optimized executable.

You can supply `CODESIGN_IDENTITY` for signing. Public distribution also needs its own signing and release checks. The original sounds are reproducible with [the sound generator](scripts/generate_iris_sounds.py).

## Contributing

Read the [contribution guide](CONTRIBUTING.md), [report an issue](https://github.com/harshwardhangalande/Iris/issues) or [support development](https://buymeacoffee.com/harshwardhangalande). Iris is available under the [MIT license](LICENSE).
