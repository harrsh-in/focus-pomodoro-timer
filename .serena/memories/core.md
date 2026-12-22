# focus-pomodoro-timer

Offline-first, dark-mode Pomodoro and Focus Timer for Android, in Flutter. Current release is 2.0.0 (versionCode 2). It is a major bump because database schema v3 wipes v1 data.

- No backend, accounts, ads or analytics. All data stays on the device.
- Layout is feature-first: `lib/core/`, `lib/features/timer/`, `lib/features/stats/`, `lib/features/settings/`. Domain logic is pure Dart, separate from widgets and platform services.
- Specs: `docs/ui-design.md` (UI) and `docs/database-and-state.md` (SQLite schema, models, timer state machine).
