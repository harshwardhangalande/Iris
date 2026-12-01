# Iris Repository Guidelines

Iris is a 100% free and open-source native macOS eye-care application licensed under the [MIT License](LICENSE).

---

## 1. Documentation & Website Sync

Whenever a visible feature, setting, behavior, or visual style changes:

1. Update `README.md` (highlights, feature subsections, screenshots, FAQ, and build instructions).
2. Update `docs/index.html` metadata, feature copy, and FAQ so documentation matches the app accurately.
3. Update affected screenshots in `docs/screenshots/` over clean matte backgrounds (`#0c0d12`) with no personal window clutter.

---

## 2. Build & Verification

- Run the full unit test suite (`swift test`) and `./bundle.sh --dev` after code changes to verify clean compilation and packaging without affecting daily `/Applications/Iris.app` installs.
- Preserve accessibility support (`Reduce Motion`, `Reduce Transparency`, `Increase Contrast`, VoiceOver) and zero idle CPU usage when popups/panels are hidden.
- Keep audio assets 100% original and MIT-reproducible via `scripts/generate_iris_sounds.py`.

---

## 3. Repository Hygiene

- Keep `plan/` or local scratch notes strictly untracked.
- Never push to remote repositories (`origin` / `private`) without explicit user approval.
- Keep `README.md`, `docs/`, and the public codebase free of competitor names and free of unshipped pricing/paid-tier mentions.
