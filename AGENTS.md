# Iris Workspace Automation & Release Rules

Whenever any feature, UI component, setting, behavior, or visual style is added, modified, or removed in Iris, **automatically perform all four workflow steps below before finishing**—without waiting for the user to ask.

---

## 1. Auto-Update Documentation & GitHub Pages Website

Every feature or UI change must be reflected immediately across all user-facing docs and website assets:

1. **`README.md`** (`README.md`)
   - Update the summary/highlights, feature subsections, Feature Comparison table, Screenshots captions, and FAQ to accurately document the new or changed behavior.
2. **GitHub Pages Website** (`docs/index.html`)
   - Update SEO/OG/Twitter meta descriptions, JSON-LD description, Hero subtitle, Showcase cards & pills, "Why Iris is Different" feature grid, and FAQ entries so the live website stays 100% current with the app.
3. **Screenshots & Mockups** (`docs/screenshots/`)
   - Whenever visible UI changes (popover, Notch Whisper, wellness popups, settings panels, break overlay, peak-end finale, or themes), regenerate the affected files in `docs/screenshots/` over clean dark matte backgrounds (`#0c0d12`, zero desktop/personal window clutter, zero missing font glyph boxes) and visually verify them with `read_file`.

---

## 2. Build & Verify

- Rebuild and test with `./bundle.sh` after code changes, and sync `/Applications/Iris.app` when packaging.
- Verify there are no compiler errors, broken local asset links in `docs/index.html`, or stale references to removed UI (e.g., old overlays/buttons).

---

## 3. Commit & Push Together to Private Repo (`private`)

- Commit application source changes alongside updated `README.md`, `docs/index.html`, `docs/screenshots/*`, and any `AGENTS.md` updates using clear commit messages.
- Push to `private` (`https://github.com/harshwardhangalande/Iris-Private.git`):
  ```bash
  git push private main
  ```
- When cutting a milestone or release version, also create/update the version tag (`vX.Y.Z`) and checkpoint branch (`checkpoint/vX.Y.Z`) on `private`.

---

## 4. Sync Docs & Website to Public Repo (`origin`)

GitHub Pages (`https://harshwardhangalande.github.io/Iris/`) deploys directly from `origin` (`https://github.com/harshwardhangalande/Iris.git`) branch `main`, folder `/docs`.

- **Strict Public/Private Boundary — NEVER push `Sources/`, `Package.swift`, `bundle.sh`, or `AGENTS.md` to `origin`.**
- Preserve `origin/main`'s Freeware `LICENSE` and public `README.md` Freeware badge/footer (linking to GitHub Releases instead of `Build from Source` and MIT footer).
- Sync `docs/` and updated public `README.md` using an isolated temporary worktree branched from `origin/main`:
  1. Fetch `origin/main` and attach a temporary worktree (`git worktree add <tmp-dir> origin/main`).
  2. Copy updated `docs/` assets and adapt `README.md` (preserving `origin/main`'s Freeware header badges, nav links without `#-build-from-source`, Download/Install focus, and proprietary Freeware footer).
  3. Inspect `git status` and `git ls-tree -r --name-only HEAD` inside the worktree to confirm zero source/build/agent files are tracked.
  4. Commit and push `HEAD:main` to `origin`, then remove the temporary worktree and delete any temporary release bundles outside `git`.
- When releasing a new app version (`vX.Y.Z`), package `Iris-vX.Y.Z.dmg` & `Iris-vX.Y.Z.zip` and publish the GitHub Release on `harshwardhangalande/Iris` with matching release notes.
