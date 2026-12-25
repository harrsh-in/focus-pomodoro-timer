# focus-pomodoro-timer

Offline-first, dark-mode Pomodoro and Focus Timer for Android, in Flutter. Current version is 2.2.1 (versionCode 5); 2.0.0 was a major bump because database schema v3 wipes v1 data.

- No backend, accounts or ads. Sessions, tags and settings stay on the device. Only network use: PostHog on EU servers for usage events and crash reports (owner decision, Dec 2026; replaced Firebase), asked on first launch (off until the user says yes), changeable in Settings. Never send PII (tag names, free text, user ids) in events.
- Layout is feature-first: `lib/core/`, `lib/features/timer/`, `lib/features/stats/`, `lib/features/settings/`. Domain logic is pure Dart, separate from widgets and platform services.
- Specs: `docs/ui-design.md` (UI) and `docs/database-and-state.md` (SQLite schema, models, timer state machine).
