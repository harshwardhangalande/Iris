# Contributing to Iris

Thank you for helping make **Iris** a faster, gentler, and more reliable eye-care companion for macOS!

## Development Setup

- **macOS 13.0+** (macOS 26+ recommended for native Liquid Glass testing)
- **Xcode 15+ / Apple Command Line Tools** (`swift 5.9+`)

Clone the repository and run the test suite:

```bash
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

Build an isolated development bundle without touching an existing `/Applications/Iris.app` installation:

```bash
./bundle.sh --dev
open ".build/Iris.noindex/Iris Dev.app"
```

Run `CI=true ./bundle.sh` for a release package in the same non-indexed directory. Running `./bundle.sh` without `CI` installs or updates `/Applications/Iris.app` and restarts that copy if it was running.

To regenerate all bundled MIT procedural audio chimes:

```bash
python3 scripts/generate_iris_sounds.py
```

## Engineering Guidelines

1. **Zero Telemetry & Privacy-First:** Never add network requests, analytics SDKs, or user-tracking mechanisms. All preferences and health stats stay locally on-device.
2. **Low Idle CPU:** Keep background animations paused when popups, break overlays, and Settings panels are hidden.
3. **Accessibility:** Respect `Reduce Motion`, `Reduce Transparency`, `Increase Contrast`, and VoiceOver labels on any UI change.
4. **Tests:** Add unit tests in `Tests/IrisTests/` for any kinematics, persistence, state-machine, or bug fix.

## License

By contributing to Iris, you agree that your contributions will be licensed under the [MIT License](LICENSE).
