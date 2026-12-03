# Architecture

## Principles

- **Feature-first clean architecture.** UI depends on providers and use cases;
  use cases depend on repository interfaces; Drift-backed repositories live in
  `data/`.
- **No unnecessary code generation.** Drift generates its query code; Riverpod,
  JSON, and domain entities are written by hand so challenge validation can
  produce precise author-facing errors.
- **Offline first.** No network dependency, backend, telemetry, or CDN exists.
- **Cross-platform by construction.** Layout decisions use available width,
  not `Platform.isAndroid`; WebView and storage details sit behind interfaces.

## Layers

```
presentation (features/*/presentation)
        │ Riverpod providers, screens, widgets
application/domain (features/*/domain, domain/usecases)
        │ entities, repository contracts, pure business rules
data (data/repositories, data/database, features/content/data)
        │ Drift, asset JSON, platform services
```

Rules of thumb:

- Widgets never execute SQL or read challenge files.
- Use cases own multi-step transactions (submit, suspend, approve).
- Domain entities contain no Flutter widgets or Drift types.
- Errors are surfaced as typed `AppFailure`s or explicit UI states, never
  swallowed.

## Startup

`SplashScreen` runs `StartupService` (through a Riverpod provider) while the
brand animation plays. The splash verifies the asset bundle, validates every
challenge JSON pack, performs a real write/read/delete cycle in app-private
storage, and restores the active local profile from the database. It then opens
the dashboard (profile remembered) or the profile picker. Database failures are
shown with a retry action; broken content is a warning so healthy levels remain
playable. No screen touches student data before these checks pass.

## Challenge content and game flow

Content is owner-supplied JSON under `assets/challenges/level_1..6/`, validated
by `ChallengeContentLoader` (see [content-format.md](content-format.md)).
Malformed files are skipped and reported with the file and field; one bad pack
never hides the rest of the game.

- `contentLibraryProvider` loads the packs once through an injectable
  `ContentSource`, so widget tests use in-memory JSON.
- `buildLevelStatuses` is a pure function over the library and one student's
  progress. It always returns six levels, keeps Level 1 open, unlocks Level N
  when 3 boxes in N−1 are completed, and only counts boxes that still exist.
- The dashboard journey card shows real installed-box progress. Level selection
  shows six fixed slots, including honest "Awaiting content" states.
- A level opens into a Super Mario-style field of `?` blocks. Tapping a block
  reveals its box in place; tapping the revealed block opens the challenge
  brief.
- Progress rows are keyed by `(student_id, level_number, box_id)`; content is
  never duplicated into SQLite.

The editor, live preview, and evaluator remain Phase 4–5 and are not faked: the
brief clearly marks "Start coding" as arriving with those phases.

## Theming and responsiveness

`AppTheme` builds Material 3 light and dark themes. `GameTheme` is a
`ThemeExtension` holding box states, XP, difficulty, editor, and preview
colours. Breakpoints are centralised in `FormFactor`:

| Width | Form factor | Intended layout |
|---|---|---|
| `< 600` | compact | single column / bottom navigation / editor tabs |
| `600–1023` | medium | two-column or rail navigation |
| `>= 1024` | expanded | desktop three-panel editor + preview |

## WebViews (Phase 4–5)

Two isolated WebViews:

1. **Editor WebView** — trusted, bundled CodeMirror 6. One JS channel
   (`MysteryEditor`) for ready/change/error events. Student HTML/CSS is only
   text inside CodeMirror, never rendered here.
2. **Preview WebView** — a trusted outer shell hosting a sandboxed iframe.
   Student HTML is parsed and sanitised in Dart; scripts, event handlers,
   external URLs, forms, and navigation are removed. The iframe has no Flutter
   bridge. A bundled probe collects computed styles and DOM facts; all scoring
   logic runs in pure Dart.

Security layers: sanitisation, CSP, iframe sandbox, navigation cancellation,
resource interception, and (release Android) no INTERNET permission.

## Evaluation (Phase 5)

The probe returns raw computed values; `EvaluationEngine` normalises colours,
lengths, keywords, and lists, compares them with tolerances, awards points,
and returns a structured result. Points are validated to sum to the challenge
maximum. Passing is an absolute score threshold (default 70/100).

## Persistence (Phase 2+)

The database is Drift + bundled SQLite with foreign keys and WAL. Schema v2
contains `students`, `app_settings`, and `box_progress_entries`; details are in
[database.md](database.md).

- **Domain models stay separate.** `StudentProfile` and `BoxProgress` are
  hand-written immutable entities; Drift row classes never leave the data layer.
- **Repositories behind interfaces.** `StudentRepository`,
  `SettingsRepository`, and `ProgressRepository` live in `features/*/domain/`,
  with Drift implementations in `data/repositories/`. Widgets depend on
  providers, not SQL.
- **Session.** `SessionController` restores `active_student_id`, validates that
  the row still exists (clearing stale ids), and exposes the signed-in profile.
  The router guards the dashboard and level screens on that state.
- **Progress.** `DriftProgressRepository` keeps the best score, attempt count,
  first completion time, and completion flag. Failing retries never erase a
  completion; deleting a student cascades to their rows.
- **Migrations.** `schemaVersion` increments with each phase; `onUpgrade` has an
  explicit case per version and never drops user data. Key/value preferences do
  not require migrations.

Challenge content remains JSON and is **not** seeded into the database. Later
tables (`attempts`, `session_events`, `teacher_accounts`, `teacher_approvals`,
`achievements`) are added by the phases that own them, with foreign keys to
`students` so per-student isolation is enforced in the schema rather than in UI
code.

## Exam sessions (Phase 6–7)

`AppLifecycleListener` distinguishes `inactive` (logged, not penalised) from
confirmed `hidden`/`paused` backgrounding (attempt suspended). Interruptions
save code, increment a counter, log an event, and put the attempt into
`awaiting_approval`. Local teacher PIN approval is required to continue. Startup
recovery handles process death without erasing code.
