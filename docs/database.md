# Local database

## Location

`getApplicationSupportDirectory()/css_mystery_game.sqlite` (app-private
storage). On Android that is inside the app's sandbox and is removed when the
app is uninstalled. Android auto-backup is disabled in the manifest.

The file is a normal SQLite database. It is **not encrypted**; the operating
system's device lock and app sandbox are the real boundary. See
[platform_limitations.md](platform_limitations.md).

## Connection settings

- Drift `NativeDatabase` with the bundled `sqlite3` native assets.
- Foreign keys enabled per connection (`PRAGMA foreign_keys = ON`).
- WAL journal mode for responsive reads while saving attempts.
- One database instance per app session, opened lazily on first query.

## Schema v2

| Table | Purpose |
|---|---|
| `students` | Local profile identity: id, display name, created/last-active timestamps. |
| `app_settings` | Key/value preferences (`theme_mode`, `active_student_id`). |
| `box_progress_entries` | Per-student best score, attempt count, completion state, and timestamps for one box. |

```sql
CREATE TABLE students (
  id             TEXT NOT NULL PRIMARY KEY,
  display_name   TEXT NOT NULL CHECK (LENGTH(display_name) BETWEEN 1 AND 32),
  created_at     INTEGER NOT NULL,
  last_active_at INTEGER
);

CREATE TABLE app_settings (
  key        TEXT NOT NULL PRIMARY KEY,
  value      TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE box_progress_entries (
  student_id     TEXT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  level_number   INTEGER NOT NULL,
  box_id         TEXT NOT NULL,
  best_score     INTEGER NOT NULL DEFAULT 0,
  attempt_count  INTEGER NOT NULL DEFAULT 0,
  completed      INTEGER NOT NULL DEFAULT 0,
  completed_at   INTEGER,
  updated_at     INTEGER NOT NULL,
  PRIMARY KEY (student_id, level_number, box_id)
);
```

Timestamps are UTC. Display code converts to local time. Drift stores
`DateTime` at second precision; repositories read rows back after writes so
callers see exactly what SQLite stored.

Challenge content is **not** copied into the database. It remains the bundled
JSON source of truth, validated at startup. Progress names a box by
`(level_number, box_id)`, so content edits do not require a progress migration.
A progress row whose box was removed is ignored by level completion logic;
it is never deleted implicitly.

## Progress rules

- A row appears on the first scored attempt.
- `best_score` is the maximum score ever earned.
- `attempt_count` increments on every scored attempt.
- `completed` becomes true the first time an attempt reaches the box's passing
  score and is never set back to false.
- `completed_at` is the first completion time; later replays keep it.
- Deleting a student cascades to their progress.
- Level unlocking is derived, not stored: Level 1 is always open, and Level N
  opens when 3 boxes in Level N−1 are completed.

## Migration policy

- `schemaVersion` is 2.
- Every future schema change increments the version and adds an explicit
  `onUpgrade` case. Tables are never dropped to "fix" a migration.
- v1 → v2 creates `box_progress_entries` and preserves `students` and
  `app_settings`.
- Attempts, exam events, and teacher tables are added by their own phases.
- New preferences do not need a migration: `app_settings` is key/value.

## Why profiles are local-only

There is no device identity, email, or account. A profile is just a row that
progress rows reference. The active profile id is stored in `app_settings` so a
restart resumes the same player; switching profile clears it.

## Testing

Unit and widget tests use `AppDatabase.inMemory()` (`NativeDatabase.memory()`),
so the real SQL and migration code is exercised without touching disk. The
migration test builds a genuine v1 file with `sqlite3`, opens it through
`AppDatabase`, and verifies the profile survives and the new table exists.

Note for widget tests: Drift schedules a zero-delay timer when a stream query is
cancelled. Tests that dispose a `ProviderScope` must pump one extra frame
before the test ends (see `_finish` in `test/widget/`). Avoid opening a
throwaway Drift stream and then awaiting a direct query in the same fake-async
test step.
