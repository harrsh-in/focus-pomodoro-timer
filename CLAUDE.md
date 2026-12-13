Act as a senior tech lead and architect. Make minor decisions yourself and state each in one line. If you are uncertain about a decision, ask before acting.

## Product

The app is an offline-first, dark-mode Pomodoro & Focus Timer for Android in Flutter (v1).

## Reference Docs

Read and follow these specifications before implementing or modifying features:

- UI layout, colors, contrast ratios, typography, and accessibility: `docs/ui-design.md`
- Local SQLite schema, Dart domain models, and timer state machine: `docs/database-and-state.md`

## Project Scope & Architecture

- **App:** Offline-first, dark-mode Pomodoro & Focus Timer in Flutter for Android (v1).
- **No backend / accounts / ads / analytics:** All data stays local on device.
- **Structure:** Feature-first layout (`lib/core/`, `lib/features/timer/`, `lib/features/stats/`, `lib/features/settings/`) with pure Dart domain logic separated from Flutter widgets and platform services.

## Engineering Rules

1. **Monotonic timing:** Compute remaining time from `targetEndEpochMs` and current epoch time—never decrement a UI tick counter.
2. **Persist on transitions:** Save `timer_snapshot` to SQLite on state transitions only, not on every UI tick.
3. **Strict contrast & touch targets:** Honor all color tokens, contrast ratios, `48dp` minimum touch targets, tabular numerals, and reduced-motion/TalkBack rules in `docs/ui-design.md`.
4. **Contextual permissions:** Request notification permission on the first `Start` tap, not at launch.

## Commands

- Analyze: `flutter analyze`
- Test: `flutter test`
- Android run: `flutter run`
- Release AAB: `flutter build appbundle --release`

## Release

When asked to create a new build or release:

1. Find what changed: `git log <latest v* tag>..HEAD`.
2. Write user-facing notes to `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt` (max 500 characters, no commit IDs). Update the listing text and screenshots in `fastlane/metadata/` if the UI or features changed.
3. Bump `version` in `pubspec.yaml`: minor/patch name as fits, `versionCode` always +1.
4. Run analyze and tests, build the AAB, and confirm it is not debug-signed (`keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab`).
5. Commit, tag `v<versionName>`, push `master` and the tag. Never move a pushed tag.
6. Give the user the `.aab` path and the notes; they publish via `docs/release-manual-steps.md`.

## Coding rule (MUST)

- You MUST load the `andrej-karpathy-skills:karpathy-guidelines` skill with the Skill tool before writing any new code, and before reviewing or refactoring code, and follow it. No exceptions, however small the change.
- If the skill isn't available in the session, stop and tell the user before writing any code. Never skip it silently.

## Working style

- Be terse. No preamble, no recap of what you just did, no restating the task.
- Read only what the task needs: search first, then read targeted line ranges, not whole files.
- Don't re-read files you just edited.
- Prefer small `Edit`s over rewriting whole files.
- Don't add tools/plugins/MCP servers or create docs/READMEs unless asked.
- Always ask before pinning or overriding a package version (pnpm `overrides`, exact versions, patches), even to fix a warning.
