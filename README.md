# Mystery Tiles

A standalone, offline mystery-tile coding game for practising HTML and CSS.

Students pick mystery tiles, reveal a challenge, write HTML/CSS in the built-in
editor, preview the rendered result, and receive an automatic score. Clues cost
20 XP each and add one bare CSS property line (for example `color:`) to the
student's code, up to one clue per property a box checks. Re-opening a bought
clue is free. Progress is local to the device, with separate local student
profiles, exam session monitoring, and a teacher-controlled approval flow.

> **Phase 3 status:** the real Level 1 “Color Code” pack (three mystery tiles)
> is installed and validated from bundled JSON. Six level slots, derived
> unlocking, the Mario-style block field, reveal-in-place briefs, and
> per-student box progress (schema v2) are complete. The CodeMirror editor, live
> preview, evaluation, exam mode, and teacher tools arrive in the following
> phases. No challenge content has been invented: the project owner supplies all
> real challenges.

## Technical baseline

- Flutter 3.47.7 / Dart 3.13.5
- Android, iOS, and Windows from one codebase
- Riverpod 3 (manual providers, no code generation)
- Drift + SQLite with native assets
- `webview_all` (Android WebView, iOS WKWebView, Windows WebView2)
- CodeMirror 6 bundled locally (added in Phase 4)
- Fully offline: no backend, cloud service, telemetry, or CDN

## Run

```bash
flutter pub get
flutter run -d <device>
```

Targets must be built on their native hosts:

```bash
flutter build apk --debug          # Linux/Windows/macOS host
flutter build ios --release        # macOS + Xcode
flutter build windows --release    # Windows + Visual Studio 2022
```

## Verify

```bash
./tool/check.sh                    # format, analyze, tests
flutter build apk --debug          # Android compile spike
```

## Project layout

```
lib/
  app/                 # material app, router, route error screen
  core/                # constants, errors, theme, responsive utilities, widgets
  data/                # drift database, repositories, data providers
  features/
    content/           # JSON models, strict loader, level status, issue UI
    levels/            # six-level map, mystery tile field, challenge brief
    progress/          # box progress domain + providers
    profiles/          # local profiles, selection, creation
    session/           # active profile restore
    dashboard/ settings/ startup/
  services/            # platform-facing services (startup checks, ...)
assets/
  challenges/          # owner-provided JSON content, one folder per level
  editor/              # bundled editor/preview assets (Phase 4)
docs/
  architecture.md
  content-format.md
  database.md
  platform_limitations.md
test/
  unit/ widget/ integration/ fixtures/
tool/
  check.sh
```

## Offline and data rules

- All content and editor assets are bundled in the app.
- The preview will run student HTML in a sandboxed iframe with no Flutter
  bridge, no student JavaScript, no external resources, and a restrictive CSP.
- Student data stays in app-private SQLite storage with foreign keys and WAL.
- Android backup is disabled for the app.
- Teacher access uses a salted PBKDF2 PIN hash, never plaintext.

See [docs/platform_limitations.md](docs/platform_limitations.md) for the honest
limits of clipboard restrictions, lifecycle monitoring, and platform builds.

## Challenge content

The app loads challenges from `assets/challenges/level_N/*.json` at runtime and
validates every pack without a Dart change. The installed Level 1 “Color Code”
pack has three boxes: font color, background color, and heading color.

- Authoring and validation rules: [docs/content-format.md](docs/content-format.md)
- Broken packs are skipped and reported by file and field; healthy levels keep
  working.
- Progress is stored per student in `box_progress_entries` and keyed by
  `(level_number, box_id)`, so content edits never require a data migration.
- Solving 3 tiles in a level unlocks the next level. Completed levels stay
  open, and revisiting a solved tile never pays XP again.
- XP only comes from solving: 5 XP for each tile's first solve and 5 XP more
every three solved tiles, plus a one-time 5 XP for opening the very first
tile of the game. Every clue costs the same 20 XP.
- Achievements are a separate badge collection on their own page. They never
award XP.
# csstyles
