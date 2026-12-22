# Code review: sweep 1

Scope: the 13 commits made on 2026-12-22, from `841d574` (docs/memory: owner decisions) to `4ebb098` (rain, stream, forest and wind sounds). About 5,300 lines added across 64 files. Reviewed and fixed by Sonnet 5.5 in the main session. A second sweep by Opus is pending.

How it was done: read every file those commits touched in `lib/` and `android/app/src/main/` in full, plus `docs/database-and-state.md`, the scripts and the test helpers.

Not read: `lib/core/theme/app_theme.dart`, `lib/core/theme/app_typography.dart`, `docs/ui-ux-feature-plan.md`, Android layouts and strings, fastlane.

Checked after the changes: `bash scripts/check.sh` passes (analyzer clean, 228 tests); `flutter build apk --debug` compiles the Kotlin changes. Not checked: anything on a device or emulator, release build.

## 1. Owner decisions made during this sweep

- **Fresh start.** The app is new, so a new database version drops all saved rows. `AppDatabase._version = 3`; no migration code, no support for old rows. Settings in shared preferences are kept.
- **Time that ran always counts.** Today, heatmap, streak, 7-day chart, tag breakdown and the day panel count focus time whether the interval finished, was stopped or was skipped. Intervals that never ran count nowhere. Any row can be deleted from the lists. The skip message now says `saved`, not `not counted`.
- **Tag lock.** The tag pill is disabled while the timer runs. Paused with time run: one question, `Your 3m session will be saved with Coding. A new session is ready with Study.` (`Cancel` or `Switch`). Switch saves the time so far as a finished session under the old tag; a new full-length focus waits, ready to start, in the same round with the new tag. The new timer does not start by itself (my choice; say if it should).

## 2. Fixed

Bugs
- **Ambient sound after another app took audio, and after a headphone unplug.** Focus loss (for example YouTube Music) stops the sound; it starts again when the user returns to the app (`TimerEffects.resendAmbient` on app show). A headphone unplug stops it for the rest of that interval (`AmbientSoundService.suppressedEndsAt`), so it never jumps to the speaker. First version suppressed both and the owner's device test showed the sound did not return after YouTube Music stopped; fixed. Not tested on a device again.
- **A failed save could block app start.** A session whose tag was deleted is saved without a tag. A snapshot that cannot be read loads as none. A snapshot pointing at a deleted tag falls back to the first tag. Still open: a real database failure (disk full) on a completion save still throws, and memory then differs from the database until restart.
- **Every settings change rewrote the timer snapshot.** Now only length or round changes do, and `SettingsRepository.save` writes only the keys that changed.
- **Foreground service crash risk** when the end time had just passed: the service now always posts its notification before it stops.
- **Daily goal stepper** showed a clamped value, not the real goal. `TimerSettings.dailyGoal` is now clamped to 15 to 480 min itself.
- **Wrong break text** after a rounds change mid-interval: the message now uses the same rule as the state machine.
- **Stats refresh race** (older load overwrote newer). Also the `selectDay` / `refresh` interleave. Tests added.
- **Stats goal stale** after a Settings change: `AppShell` now listens to the settings controller.
- **Notification permission asked only once**, even if the app died during the prompt: the flag is now set after the answer.
- **Calls after dispose** in the timer controller are guarded.
- **Tag dialog** stuck with a disabled Create button after an unexpected error.
- **History cut cycles** at the 30 day edge: it now lists whole cycles that began inside the window.

Performance
- The Timer screen rebuilt fully every second. Only the ring does now (`TimerController.secondTicks`); the tag and manage sheets no longer rebuild each second either.
- Repeated ambient sound calls are skipped when nothing changed.
- `MediaPlayer.prepare()` on the main thread replaced by `prepareAsync` (service and preview).

Cleanup
- `lastCompletedSession` removed (never read in `lib/`).
- `ProgressNotification` no longer crashes on a null title; `_HeatmapPainter` repaints on text style change; `WeeklyFocusChart` uses `listEquals`; `ChoiceSheet` reads the selection once per build.
- `docs/database-and-state.md`: the stale copy of the Dart models is replaced by pointers to the files; schema and rules updated. `docs/ui-design.md` and the memory `decisions` follow the decisions in section 1.

## 3. Modularisation done

- `core/widgets`: `tag_dot`, `confirm_dialog`, `surface_card`, `list_sheet`, `choice_sheet`. `core/utils/clock_format`. `core/theme/tag_palette` (one source for tag colours, seed tags and the picker). `core/platform/sound_ids` (one `noSoundId`).
- `SessionType.label` replaces four copies of the same names.
- Stats domain split: `stats_models.dart` (models moved out of the data layer), `cycle.dart`, `history_grouping.dart`, `insights.dart` replace `cycles.dart`.
- Settings: `setting_rows.dart` (stepper, switch, choice rows, group) and `sound_sheets.dart` (chime and focus sound sheets) out of `settings_screen.dart`.
- Timer tags: `tag_selector_pill`, `tag_selector_sheet`, `manage_tags_sheet`, `tag_dialog` replace one 500 line file.
- `TimerEffects` (`timer_effects.dart`) holds the platform side effects (wakelock, sound, notifications, alarms, chime) that were in `TimerController`; the controller keeps state, persistence and the ticker.
- `WorkTag.fromMap` next to `toMap`.
- Tests mirror the `lib/` layout; `insertSession` in `test/helpers/test_database.dart` replaces six hand-written row inserts.

## 4. Open or accepted

- `TimerState.copyWith` still has four `clearX` flags. Left alone: low value, many call sites.
- `StatsRepository.load` runs the all-time day-total query on every refresh. Needed for streak, best weekday and the year heatmap. Revisit after years of data.
- Controllers and `AudioService` are never disposed (they live as long as the app).
- The daily goal cannot return to "default" once set. The default (focus × rounds) may be off the 15 minute grid.
- Deleting the active tag while a focus has time run switches its tag to the first remaining tag without asking: the old tag no longer exists.
- `_TagBreakdown` division by zero: not reachable now, since every counted row has time run.
- Earlier claim retracted: `ListView(children:)` in History builds elements lazily, so it needed no change.

## 5. For the Opus sweep

- Native ambient service: the new suppression rule (M1), foreground service rules on Android 12 to 15, wake lock, audio focus on API 26+. Needs a device.
- State machine: `splitForTag` (round, cycle and alarm handling), settings changed mid-cycle, skip from `completed`.
- `TimerEffects` extraction: ordering of ambient, progress and alarm calls (a stop must be sent before the progress notification).
- Day keys across time zone and daylight saving changes (`local_day_key` is stored once).
- Notification channel deletion in `_useOnlyChannel` (removes shown notifications, system settings churn).
- Not covered by tests: Kotlin code, `AmbientService.sync` repeat handling in the real service, the heatmap with stopped time.
