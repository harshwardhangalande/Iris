# Iris for macOS

A native, lightweight macOS break reminder and eye-strain prevention application inspired by Commercial Break Apps.

## ✨ Features

- **Menu Bar Resident (`LSUIElement = true`)**:
  - Unobtrusive status bar item displaying current work countdown (e.g. `18m`) or break countdown (`20s`).
  - Interactive popover with `[ Now | Stats ]` tabs, live countdown timer, and quick controls.
  - Semicircular rainbow screen score gauge with relaxed eyes.
  - Gear dropdown menu with quick actions, settings, and controls.
- **20-20-20 Rule & Long Rest Cycles**:
  - **Short Breaks**: Every 20 minutes, 20 seconds of resting eyes on distant objects.
  - **Long Breaks**: Every 60 minutes, a 5-minute break to stand up, stretch, and hydrate.
  - Custom rotating guidance messages for vision relaxation, posture, and breathing.
- **Full-Screen Multi-Display Overlay**:
  - Full-screen `NSWindow` across all connected displays (`.screenSaver` window level).
  - Ambient animated visual themes: *Aurora Glow*, *Flowing Waves*, *Floating Fireflies*, and *Minimal Frosted Glass*.
  - Smooth animated progress ring with live second-by-second countdown.
- **System Idle Detection (IOKit HID)**:
  - Uses `IOHIDSystem` (`HIDIdleTime`) to detect when you step away from your Mac.
  - Automatically pauses work timer while away and seamlessly resets/resumes upon return.
- **Discipline Modes**:
  - **Gentle**: Skip breaks with a single click or the Escape key.
  - **Firm**: Hold the skip button for 3 seconds to ensure intentional skips.
  - **Strict**: Breaks cannot be skipped; enforces the full break period.
- **Smart Pause & Meeting Detection**:
  - Automatically pauses during video calls (Zoom, Microsoft Teams, Webex, Google Meet, FaceTime, Slack calls).
  - Pauses during screen sharing or recording (OBS, QuickTime).
- **Wellness Micro-Reminders**:
  - Periodic gentle chime and floating HUD pill to blink eyes or correct posture.
- **Audio Experience**:
  - Audio chimes for break start, break end, ticking, and micro-reminders across 8 sound themes (*Gentle Bell, Bubbles, Soft Flute, Acoustic Harp, Grand Piano, Twinkle, Whoosh, Iris Classic*).
- **Daily Statistics & Eye Health Score**:
  - Tracks completed, snoozed, and skipped breaks, as well as total screen time.
  - Calculates daily Eye Health Score (0–100%).
- **Full Settings Window**:
  - Native SwiftUI Preferences with tabs: *Schedule*, *Discipline*, *Theme & Sound*, *Wellness*, *Smart Pause*, and *Stats*.

---

## 📁 Project Structure

```
Commercial Break Apps/
├── Package.swift                    # Swift Package definition
├── bundle.sh                        # Release build & .app packaging script
├── Iris.app/                        # Ready-to-run macOS Application Bundle
│   └── Contents/
│       ├── Info.plist               # LSUIElement: true, metadata
│       ├── MacOS/Iris               # Compiled Universal arm64 binary
│       └── Resources/               # AppIcon, Sounds, Fonts
├── Resources/
│   ├── AppIcon.icns
│   ├── Info.plist
│   ├── Fonts/
│   └── Sounds/
└── Sources/
    └── Iris/
        ├── App/
        │   └── IrisApp.swift        # App entry point & NSApplicationDelegate
        ├── Models/
        │   ├── AppSettings.swift    # Persisted settings (UserDefaults)
        │   ├── BreakType.swift      # Break definitions & guidance messages
        │   └── DisciplineLevel.swift# Gentle / Firm / Strict modes
        ├── Managers/
        │   ├── AudioPlayerService.swift # Sound playback engine
        │   ├── IdleDetector.swift       # IOKit HID idle time monitoring
        │   ├── MeetingDetector.swift    # Smart pause during calls & screen recording
        │   ├── StatsManager.swift       # Daily metrics & eye score calculation
        │   ├── TimerManager.swift       # Core work/break state machine
        │   └── WellnessManager.swift    # Blink & posture micro-reminders
        ├── Views/
        │   ├── AmbientBackgroundView.swift # Shaders & visual themes (Aurora, Waves, Fireflies)
        │   ├── BreakOverlayView.swift      # Full-screen break countdown interface
        │   ├── MenuBarPopoverView.swift    # Rich menu bar popover (Now / Stats)
        │   └── SettingsView.swift          # Tabbed preferences interface
        └── Windows/
            ├── BreakOverlayController.swift# Multi-screen fullscreen window manager
            └── MenuBarManager.swift        # NSStatusItem & popover controller
```

---

## 🚀 Running & Building

### 1. Launch the Ready App
```bash
open Iris.app
```

### 2. Run from Source (Debug Mode)
```bash
swift run
```

### 3. Rebuild and Repackage Release
```bash
./bundle.sh
```
