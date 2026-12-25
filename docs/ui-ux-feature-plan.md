# UI/UX and Feature Plan

Status: proposal from an Opus planning pass. Nothing here is built or approved yet. Its colours are out of date: the current ones are in `docs/ui-design.md` §3.

How this was made:

- Opus read a digest and a bundle of the source, docs and manifest, plus the UI UX Pro Max skill rules (ux-guidelines, charts, flutter).
- The lead checked these claims against the repo: `ProgressNotification.kt` exists next to `MainActivity.kt`; `AndroidManifest.xml` has no `android:allowBackup` attribute.
- Not checked by the lead: line numbers, all other claims below. Items marked "not verified" need a check before building.

## Owner decisions (these override the Opus recommendations below)

- Ambient sound keeps playing with the screen off (Phase B, foreground service). Phase A is not shipped alone. Release 1.4 must be re-planned around the service before building (see 3.2).
- Skipped and stopped focus minutes do not count toward Today, heatmap or streak. They are stored and shown only in cycle details.
- Auto Backup is turned off: set `android:allowBackup="false"` in `AndroidManifest.xml`. The privacy policy text stays as written. Users lose app data when they change phones.
- Auto-start catches up while the phone is locked: the next interval starts when the previous one ends, with a second alarm while the app is hidden. Built in release 1.2.
- Colours stay unchanged.
- Decided by the lead, not yet confirmed by the owner (reversible): daily goal is a minutes stepper (Q4 option a); Forest and Stream use CC0 recordings, Rain and Brown noise are generated (Q3 option b).

## 1. Facts that shape the plan

- Light and dark themes already exist. `lib/app.dart` hardcodes `ThemeMode.system`, so the theme choice needs only a saved setting and a wire-up.
- The database is at version 1 with no `onUpgrade`. Cycle history needs the first migration.
- `focus_sessions` stores only completed intervals. `actual_duration_sec` always equals `planned_duration_sec`. Skip and Reset write nothing. There is no start time, no cycle id and no round number.
- The app has custom native code: `ProgressNotification.kt`, reached through the method channel `com.harrsh.pomodoroapp/progress_notification`. Its contents were not read.
- Auto-start does not run while the phone is locked. In `pomodoro_state_machine.dart` the auto-start branches set `targetEndEpochMs = now + planned`. With the app hidden there is no ticker, so the next interval really starts when the user reopens the app, and no alert fires at its end.
- Auto Backup may copy `pomodoro.db` and preferences to the user's Google Drive, because `allowBackup` is not set (default true). `docs/privacy-policy.md` says the data never leaves the device. `build.gradle` and other manifests were not checked.

## 2. UI/UX audit (ranked)

Priority 1: correctness and trust

1. Skip and Reset discard work with no confirmation and no record (`timer_screen.dart`, `_Controls`). Record skipped and stopped intervals (section 6). Show a SnackBar such as "Focus skipped · 18m not counted" when a started focus is skipped. With the work recorded, Reset needs no dialog.
2. Stats go stale. `app.dart` refreshes Stats only when its tab opens, and the tabs sit in an `IndexedStack`. A session that ends while Stats is on screen is not shown, and "Today" is wrong after midnight. Refresh when a session is recorded, and on app resume while Stats is selected.
3. History start times are wrong for paused sessions. `session_history_tile.dart` uses `start = end - duration`. Use the new `started_at_ms`. For old rows show an estimated start with "~".
4. Auto-start while locked does not behave as the setting suggests. Decided: make it catch up (release 1.2).
5. Auto Backup versus the privacy policy. Decided: set `android:allowBackup="false"`.

Priority 2: discoverability and feedback 6. One "Reset" label covers two actions. Mid-interval it resets the interval. At interval start it starts over from round 1. Switch the label, tooltip and TalkBack text between "Reset interval" and "Start over". 7. The mode bar is disabled while running with no visual cue (`mode_segmented_bar.dart`). Draw unselected labels in `borderInteractive` when disabled. Existing token. 8. The ring caption always says "ROUND x OF y". During a short break show "NEXT: ROUND x+1 OF y". During a long break show "CYCLE DONE · NEXT: ROUND 1". Update the Semantics label too. 9. The tag sheet has no "No tag" row, although `selectTag(null)` works (`tag_selector_sheet.dart`). Add it. 10. History stops at 100 items with no footer (`StatsRepository.historyLimit`). Add a footer. The heatmap day panel reaches older days. 11. The Stats empty state is one line of text. Use one card, "No focus sessions yet", with a "Start focusing" button that switches to the Timer tab. 12. No goal or progress on the Timer screen. See the daily goal in section 5.

Priority 3: accessibility and microcopy 13. Stats section titles ("LAST 7 DAYS", "BY TAG", "HISTORY") are not `Semantics(header: true)`. Move `_SectionHeader` from `settings_screen.dart` to a shared widget. 14. KPI labels are unclear. Use "Focus today", "Sessions today", "Streak". 15. The delete dialog is generic. Name the session, for example "Delete 25m Coding session (14:05)?" with buttons "Delete" and "Keep". 16. The chime sheet subtitle "Tap to preview" is wrong, because a tap also selects. Use "Tap to select and preview". 17. Changing intervals mid-run is unexplained. Add a line under INTERVALS: "Changes apply from the next interval." 18. In the 7-day chart, today differs from other days by colour only (`weekly_focus_chart.dart`). Make today's label weight 600 as a non-colour cue. 19. Tag dots with palette colours (amber, green, blue) are faint on light surfaces. Optional: a 1dp `borderInteractive` ring around the dot in light theme only. 20. Doc drift: `docs/ui-design.md` says the 7-day chart is "Mon–Sun". The code shows a rolling 7 days ending today. Fix the doc line when touching that area. 21. `timer_screen.dart` `_ringSize` has `fixedHeight = 32+48+16+48+32+32+56`. Any new row on the Timer screen must be added to it, or the ring overflows.

## 3. Requested items

### 3.1 Theme: Dark, Light, System (size S)

- Control: a 3-way segmented control in a new APPEARANCE section at the bottom of Settings.
  - Order: Dark (moon, `Icons.dark_mode_outlined`), Light (sun, `Icons.light_mode_outlined`), System (desktop, `Icons.desktop_windows_outlined`).
  - Each segment has an icon and a text label, 48dp tall. TalkBack reads "Dark theme", button, selected state.
- Make `ModeSegmentedBar` generic: `SegmentedBar<T>` in `lib/core/widgets/segmented_bar.dart`, with optional icon. The timer mode bar, theme control, Stats tabs and heatmap range all use it. Do not use Material `SegmentedButton`; its selected fill would bring in a blue accent.
- State: `SettingsController` gets `ValueNotifier<ThemeMode> themeMode` and `setThemeMode()`.
  - Keep it out of `TimerSettings` and out of `notifyListeners()`. Otherwise `main.dart` calls `timerController.updateSettings`, which resets an idle timer and writes the snapshot for nothing.
  - `PomodoroApp` wraps `MaterialApp` in a `ValueListenableBuilder`.
- Persistence: preference key `settings.theme_mode`, values `system|light|dark`, default `system`.
- First frame: preferences load before `runApp`, so Flutter's first frame is correct. The Android launch window (`values` / `values-night`) can flash the other theme when the choice differs from the phone setting.
  - Ship without native code and measure on a device.
  - If the flash shows: on API 31+ call `UiModeManager.setApplicationNightMode` through a small method channel in `MainActivity` (about 15 lines; not verified that this fixes the launch screen). On API 24–30 accept the flash.
- Files: `lib/app.dart`, `settings_repository.dart`, `settings_controller.dart`, `settings_screen.dart`, `mode_segmented_bar.dart` (moves to core), `timer_screen.dart`, `docs/ui-design.md`.
- Tests: repository round trip and default; app test where choosing Dark gives dark brightness on a light platform; settings semantics show selected; timer mode bar still works.

### 3.2 Ambient focus sound (Phase A size M, Phase B size L)

Decision: the owner chose Phase B (screen-off playback). Phase A below is the simpler design Opus recommended; its rules and controls (sound list, volume, Settings section, Timer button) still apply, but playback must move into the foreground service. Open points to settle before building: service start and stop rules tied to `targetEndEpochMs`, notification reuse, audio focus, headphone unplug.

Phase A (Opus recommendation, not chosen alone): play only while the app is open.

- Rule: play when the app is visible, the timer is running and the interval is Focus. One line in `TimerController._syncRuntime`: `_ambient.sync(playing ? settings.ambientId : null, settings.ambientVolume)`. `sync` does nothing when nothing changed, like `WakelockService.setEnabled`.
- This covers pause, break, completion, reset, skip, mode change, app hidden, app shown again and cold start into a running focus, with no extra code.
- No new permission, no native code, no new package (`audioplayers` is already used).
- Settings copy: "Plays during focus while Pomodoro is open."

Phase B (chosen): keep playing with the screen off.

- Needs a native foreground service of type mediaPlayback in Kotlin. It loops the sound, stops itself at `targetEndEpochMs`, handles audio focus loss and headphone unplug, and ideally reuses the progress notification.
- Needs `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permissions, a Play Console foreground-service declaration, and a privacy policy edit.

Not in Phase A: playback with the screen off, pause on headphone unplug (audioplayers support not verified), fades, sound during breaks, mixing sounds.

Sounds: Rain, Stream (water), Forest (birds), Brown noise, and None (default).

- Brown noise and Rain: generate in `tool/generate_chimes.py`. 22.05 kHz mono 16-bit WAV, 10–20 s loops, about 0.4–0.9 MB each, loop ends crossfaded.
- Forest and Stream: synthetic versions sound fake. Use CC0 recordings (for example Freesound filtered to CC0), trimmed to 30–60 s, seam crossfaded, OGG Vorbis mono 64 kbps, about 0.3–0.5 MB each. Keep source links as comments in the script (question Q3).
- Total size budget: 2 MB or less.

Audio setup:

- A second `AudioPlayer` with `ReleaseMode.loop` and `AudioContextAndroid(usageType: media, contentType: music, audioFocus: gain)`. Android then ducks the ambient sound for the chime and other notification sounds.
- Starting a sound pauses other music apps. Say so in the sheet: "Pauses other audio".
- Whether audioplayers pauses on focus loss (calls) is not verified. Test by hand.
- Volume: a "Sound Volume" stepper, 10% to 100% in steps of 10, default 50%. A stepper keeps TalkBack adjust and 48dp targets.

Controls:

- Settings: new section FOCUS SOUND with "Background Sound" (sheet like `_ChimeSheet`) and "Sound Volume" (hidden when None).
- Timer screen: a 48dp headphones icon button right of the tag pill, in the same row, so `fixedHeight` does not change. Filled when a sound is chosen. Semantics: "Focus sound: Rain. Change". Opens the same sheet.
- In the sheet, a tap selects and previews. On close, `timerController.syncAmbient()` restores the rule.

Data: `TimerSettings` gets `ambientId` (default `none`) and `ambientVolume` (default 50). Keys `settings.ambient_id`, `settings.ambient_volume`. No schema change.

Files: new `lib/core/platform/ambient_service.dart`, `timer_models.dart`, `settings_repository.dart`, `settings_screen.dart`, `timer_controller.dart`, `timer_screen.dart`, `main.dart`, `tool/generate_chimes.py`, `assets/sounds/`, `docs/ui-design.md`.

Tests: a fake ambient service in `test/helpers/fake_platform.dart`; one controller test each for start focus plays, pause stops, move to break stops, break silent, hide stops and show plays, None never plays, volume change calls `setVolume`.

Risks: users may expect sound with the screen off; audio focus behaviour not verified; sound goes to the speaker after headphone unplug (Phase A); app grows by up to 2 MB.

### 3.3 History with cycles (size L)

Decision: add columns in schema v2. Do not guess cycles from old rows, because Skip, Start over, settings changes and long gaps make that ambiguous. Old rows are not backfilled and show as plain session rows under their day.

What a row stores: start time, cycle key (`cycle_start_ms`, the start time of the cycle's first interval), round number, rounds setting at the time, and outcome (`completed`, `skipped`, `stopped`). Pause time is not stored. It is worked out later as (end − start) − time run. No writes on ticks.

Recording rules (in the pure state machine). Every interval that leaves its slot writes one row:

- Completed: `completed`.
- Skip: `skipped`, even if never started (0 s), so a skipped break shows in the cycle.
- Reset, Start over, or mode change while paused, on an interval that had started: `stopped`, with the time actually run.

Partial or odd cycles:

- A cycle is complete when it has completed focus rows for rounds 1..N and ends with a long break (completed or skipped). Otherwise the card says "2 of 4 rounds".
- If rounds or durations changed inside a cycle, show "Settings changed during this cycle".
- A cycle that crosses midnight is listed under the day it started.
- A cycle open at upgrade time starts mid-way (for example "rounds 3–4"). Accepted.

UI (Stats, History sub-tab):

- Day headers use the existing `formatDayHeader`.
- Each cycle is a card (`bgSurface`, `borderSubtle`, radius 12) built on `ExpansionTile` with shapes overridden.
  - Header: "Cycle · 4 of 4 rounds" and total wall time, for example "2h 41m".
  - Line 2: "09:02–11:43 · Focus 1h 40m · Breaks 32m · Paused 9m · Waiting 20m".
  - Line 3: "Planned 2h 10m (+31m)".
  - Expanded: one row per interval with tag dot (focus only), "Round 2 · Focus", start–end, duration, outcome as text ("Skipped", "Stopped at 12m"), and the existing 48dp delete button.
  - TalkBack: one summary label for the collapsed card.
- Query: all intervals of all types for the last 30 days, using `idx_sessions_completed_at`. Footer: "Showing the last 30 days. Tap a day on the heatmap for older days."

Insights card (Overview). At most 3 lines, each hidden until it has enough data:

| Insight                                                    | Needs                     | Minimum data                 |
| :--------------------------------------------------------- | :------------------------ | :--------------------------- |
| Cycles take 2h 38m on average (planned 2h 10m)             | v2                        | 3 complete cycles in 30 days |
| You wait 6m on average before starting focus after a break | v2 start time             | 10 intervals                 |
| About 4m paused per focus session                          | v2                        | 10 intervals                 |
| You finished 82% of the focus rounds you started           | v2 outcome                | 10 started                   |
| You skip 40% of breaks                                     | v2                        | 10 breaks                    |
| Most of your focus happens 9–11 am                         | v1 data (start estimated) | 10 sessions                  |
| Best weekday: Tue                                          | v1 data                   | 14 days                      |
| This week 6h 20m vs last week 5h 10m (+23%)                | v1 data                   | none                         |

- Not shown, because the data cannot support it: average length of completed focus (always equals planned), focus quality, distraction counts.
- "You usually finish 3 rounds": show only if one value covers 60% or more of cycles.

Code shape: pure grouping and insight functions in new `lib/features/stats/domain/cycles.dart`. The repository returns raw rows. The controller holds results.

Files: `app_database.dart`, `timer_models.dart`, `pomodoro_state_machine.dart`, `timer_snapshot_repository.dart`, `timer_controller.dart`, `stats_repository.dart`, new `cycles.dart`, `stats_controller.dart`, `stats_screen.dart`, new `widgets/cycle_card.dart`, `session_history_tile.dart`, `docs/database-and-state.md`.

Tests: migration (section 6); one state machine case per recording rule; snapshot round trip with null new columns; totals exclude non-completed rows; grouping cases (complete, partial, settings changed, old rows, across midnight); each insight hidden below its minimum.

Risks: the sessions table now holds rows that are not completed, so any query without the outcome filter over-counts (use one filter constant). A changed phone clock distorts durations (clamp at 0 or above).

### 3.4 Heatmap (size M)

Placement: Stats gets two sub-tabs, "Overview | History", using `SegmentedBar<T>`. Overview order: KPIs, Heatmap card with day panel, Last 7 days, By tag, Insights. Keep the 7-day chart, because it shows the target line and is in the store screenshots.

Range and layout:

- Default 12 weeks. On a 360dp phone: 288dp minus a 28dp weekday column leaves 260dp, 12 columns with 3dp gaps, cells of about 19dp.
- Year option: 53 columns of 12dp cells in a horizontal `SingleChildScrollView(reverse: true)`, which opens at today. The page itself never scrolls sideways.
- Week starts on Monday, matching the rest of the app.
- Month names above the column where a month starts (skip if within 3 columns of the previous label). Weekday labels Mon / Wed / Fri on the left in `captionMono`, `textSecondary`.
- Today: 1dp `textSecondary` outline. Selected day: 2dp `textPrimary` outline.

Intensity is measured against the daily goal (section 5). Four steps using existing tokens:

| Step | Meaning           | Dark (on `bgSurface` #141417)                                                  | Light (on `bgSurface` #F4F4F5)                                             |
| :--- | :---------------- | :----------------------------------------------------------------------------- | :------------------------------------------------------------------------- |
| L0   | 0 min             | no fill, 1dp `borderSubtle` outline (about 1.2:1, decorative: "no data")       | no fill, 1dp `borderSubtle`                                                |
| L1   | under 50% of goal | `borderInteractive` #63636B, 3.09:1 (documented)                               | `borderInteractive` #85858E, 3.33:1 (documented)                           |
| L2   | 50–99% of goal    | `textSecondary` #A1A1AA, 7.0:1 (documented)                                    | `textSecondary` #52525B, 7.0:1 (documented)                                |
| L3   | goal met          | `textPrimary` #FAFAFA, 17.4:1 (documented), plus 3dp centre dot in `bgSurface` | `textPrimary` #18181B, 16.1:1 (documented), plus centre dot in `bgSurface` |

- Contrast between neighbouring steps is not in the docs. Opus calculated about 2.3:1 per step in dark and 2.1–2.3:1 in light. Add this to `test/core/theme/app_colors_test.dart`.
- Not colour alone: the centre dot marks a met goal; the legend shows real thresholds ("0 · <50m · 50m+ · 1h 40m goal"); the selected day's value is shown as text; every cell has a TalkBack label.

Interaction and accessibility:

- Cells are smaller than 48dp. One `GestureDetector` covers the grid and snaps a tap to the nearest cell.
- The day panel has "‹" and "›" buttons (48dp) to move one day at a time, so precise tapping is never needed.
- TalkBack: the painter's `semanticsBuilder` gives each cell a rect, a label such as "Tue, Dec 2: 3 hours 20 minutes, 8 sessions, goal met", and a tap action. A summary label sits at the top of the card. Year view uses one node per week.

Day panel: "Tue, Dec 2 · 3h 20m · 8 sessions", then that day's sessions as `SessionHistoryTile` rows. Query by `local_day_key` (indexed). Defaults to today. This also makes old days reachable.

Summary line: "46 active days · Best: Tue, Dec 2 (3h 20m) · Longest streak 12d".

"When do I focus most": only the insight line in 3.3 for now. A 7×24 grid is too dense; a 24-bar chart is LATER.

Empty state: an all-L0 grid and "Your focus days will fill in here."

Performance: no new query. `StatsRepository.load` already runs an all-time `GROUP BY local_day_key` and discards it. Expose it as `Map<String, ({int sec, int n})>` (about 365 rows a year). The painter repaints only when data or selection changes.

Files: `stats_repository.dart` (expose per-day map, add `dayDetail`), `stats_controller.dart` (`selectedDay`, `selectDay`), new `widgets/focus_heatmap.dart`, `stats_screen.dart`, `time_formatter.dart` (month short-name helper).

Tests: step function per boundary; one cell semantics label; tap snapping; prev/next across a month; `dayDetail` returns only that day's completed focus; year view starts at the end.

Risk: low. Watch month labels at very large text sizes (use `FittedBox`).

## 4. Extra features

| Feature                                                    | Value    | Effort | Risk | Verdict | Reason                                                                                                                                                                              |
| :--------------------------------------------------------- | :------- | :----- | :--- | :------ | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Daily focus goal set by the user, progress on Timer screen | High     | S      | Low  | KEEP    | Drives heatmap steps and the target line. Caption "Today 1h 15m of 1h 40m" under the tag row (update `fixedHeight`). Stats must load at startup.                                    |
| Tag management (rename, recolour, delete)                  | High     | M      | Low  | KEEP    | Typos and stale tags are stuck today. Delete uses the existing `ON DELETE SET NULL`. If the active tag is deleted, select the first tag. Entry: "Manage tags" row in the tag sheet. |
| Weekly comparison and insights                             | Med-High | S      | Low  | KEEP    | Part of the insights card. No new screen.                                                                                                                                           |
| Notification actions (Pause, Resume, Skip)                 | High     | L      | High | LATER   | App process may be dead. Needs native state handling in `ProgressNotification.kt`.                                                                                                  |
| +5 min extend                                              | Med      | S-M    | Med  | LATER   | Needs a "planned vs extended" field and room on the controls row. Best LATER candidate.                                                                                             |
| Data export and import                                     | Med      | M      | Med  | LATER   | Needs a package or native file code and a privacy policy edit. Auto Backup already covers phone changes (Q5).                                                                       |
| Home-screen widget                                         | Med      | L      | Med  | LATER   | Native, and the snapshot must be shared.                                                                                                                                            |
| Quick Settings tile                                        | Low-Med  | M      | Med  | LATER   | Native, overlaps with the notification.                                                                                                                                             |
| Landscape and tablet layout                                | Low      | M      | Low  | LATER   | Audience is phone-first.                                                                                                                                                            |
| Localisation                                               | Med      | M      | Low  | LATER   | No setup exists. Do it once copy is stable.                                                                                                                                         |
| Undo instead of delete dialogs                             | Med      | S      | Low  | LATER   | Specific dialog copy (audit 15) is enough for now.                                                                                                                                  |
| Session notes, "what did I finish" prompt                  | Low-Med  | M      | Low  | SKIP    | Adds friction after every session. Needs a column and text UI.                                                                                                                      |
| Distraction counter                                        | Low      | S      | Low  | SKIP    | Pause time and skips in v2 cover this honestly.                                                                                                                                     |
| Long-press duration presets                                | Low      | S      | Med  | SKIP    | Hidden gesture. Steppers exist.                                                                                                                                                     |
| Do Not Disturb during focus                                | Med      | M      | High | SKIP    | Needs notification-policy permission. If the app is killed, DND can stay on and users miss calls.                                                                                   |
| Onboarding                                                 | Low      | S      | Low  | SKIP    | Spec says none. Use empty-state calls to action.                                                                                                                                    |
| Custom haptic patterns                                     | Low      | S      | Low  | SKIP    | The notification channel already vibrates.                                                                                                                                          |

## 5. Daily goal

- A "Daily Goal" minutes stepper in Settings: 15m to 8h in steps of 15m. Until the user changes it, the goal stays focus length × rounds (today's derived target in `app.dart` `_dailyTarget`).
- Used by: the 7-day chart target line, heatmap steps, and the Timer screen progress caption.
- Key: `settings.daily_goal_minutes`.

## 6. Data model and migration (schema v2)

`AppDatabase._version = 2`, add `onUpgrade: _onUpgrade`. `_onCreate` keeps the v1 DDL and seeding, then calls `_onUpgrade(db, 1, 2)`, so new installs and upgrades share one path. sqflite runs both in a transaction.

```sql
ALTER TABLE focus_sessions ADD COLUMN started_at_ms INTEGER;   -- first Start of the interval; NULL = legacy, or skipped before starting
ALTER TABLE focus_sessions ADD COLUMN cycle_start_ms INTEGER;  -- cycle key = first start in the cycle; NULL = legacy
ALTER TABLE focus_sessions ADD COLUMN round_number INTEGER;    -- 1..total_rounds
ALTER TABLE focus_sessions ADD COLUMN total_rounds INTEGER;    -- rounds setting when recorded
ALTER TABLE focus_sessions ADD COLUMN outcome TEXT NOT NULL DEFAULT 'completed'; -- completed | skipped | stopped
ALTER TABLE timer_snapshot ADD COLUMN interval_start_ms INTEGER;
ALTER TABLE timer_snapshot ADD COLUMN cycle_start_ms INTEGER;
```

- No CHECK on `outcome`: the Dart enum's `byName` enforces values, and this avoids CHECK-in-`ADD COLUMN` differences on older Android SQLite.
- No new index. The 30-day query uses `idx_sessions_completed_at`.
- `completed_at_ms` now means "ended at" for skipped and stopped rows. Document this in `docs/database-and-state.md`.
- No backfill. Old rows get `outcome = 'completed'` from the default and NULL elsewhere. An old snapshot has NULL starts until the next Start.

Domain:

- New enum `SessionOutcome { completed, skipped, stopped }`.
- `FocusSessionRecord` gets `startedAtMs`, `cycleStartMs`, `roundNumber`, `totalRounds`, `outcome`, all in `toMap`.
- `TimerState` gets `intervalStartMs` and `cycleStartMs`, with `clearIntervalStart` and `clearCycleStart` in `copyWith`.

State machine (`pomodoro_state_machine.dart`):

- One private `_run(state, now)` used by `startOrResume`, the auto-start branch of `skip`, and the auto-start branch of `onTickOrAlarm`. It sets running and the target end, and sets `intervalStartMs` and `cycleStartMs` only if empty. This removes 3 duplicated blocks.
- One private `_record(state, now, outcome, localNow, id)` builds a row. Time run = planned − remaining at `now`.
  - `onTickOrAlarm`: completed (as today).
  - `skip`: skipped (always).
  - `reset`, `resetRounds`, `selectSessionType`: stopped, only if `intervalStartMs != null`.
  - These methods therefore take `localNow` and `idGenerator`, like `onTickOrAlarm`.
- `_prepareNextInterval` always clears `intervalStartMs`. It clears `cycleStartMs` when moving to round 1 after a long break. `resetRounds` also clears `cycleStartMs`.
- Pause is unchanged. Snapshot writes stay on transitions only.

Repositories:

- `TimerSnapshotRepository`: read and write the 2 new columns.
- `StatsRepository`:
  - Filter constant becomes `_focus = "session_type = 'focus' AND outcome = 'completed'"`. The unprefixed `outcome` is unambiguous because `tags` has no such column.
  - Expose the all-time per-day map; add `dayDetail(dayKey)`; add `recentIntervals(sinceMs)` (all types and outcomes, joined with tags).
  - Remove `historyLimit` once History uses the 30-day window.
- `TagRepository`: `rename`, `recolor`, `delete`, with a case-insensitive duplicate check like `create`.
- `SettingsRepository` new keys: `settings.theme_mode`, `settings.ambient_id`, `settings.ambient_volume`, `settings.daily_goal_minutes`.

Migration test (`test/core/database/app_database_test.dart`): create a v1 database file with the v1 DDL and 3 rows (temporary file, because an in-memory database cannot be reopened). Open with `AppDatabase.open(path:)`. Check rows intact, `outcome = 'completed'`, new columns NULL, and `PRAGMA table_info` equal to a fresh install.

## 7. Build order

Release 1.1: theme and quick fixes (S)

- Scope: 3.1; audit items 2, 6, 7, 9, 11 to 18.
- Tests: theme repository round trip; app theme switch; segmented bar semantics; Reset label per state; "No tag" row; Stats refresh after a recorded session.
- Manual check:
  1. Phone in light mode, choose Dark, cold start. Note whether the launch flash shows.
  2. With TalkBack, go through the theme segments.
  3. Finish a session while on Stats and confirm KPIs update.

Release 1.2: schema v2 and honest recording (M). Ship early so cycle data builds up before the cycle UI arrives.

- Scope: section 6; audit 1 (record skips and stops, skip SnackBar), 3 (real start times), 8 (ring caption); Q6 if option (a).
- Tests: migration; recording rules; snapshot round trip; totals ignore skipped and stopped rows.
- Manual check:
  1. Install over a 1.0 build with data. History and streak must be unchanged.
  2. Pause a focus for 2 minutes and let it complete. History shows the real start time.
  3. Skip a running focus. SnackBar appears and Today does not change.

Release 1.3: daily goal and heatmap (M)

- Scope: section 5; 3.4 (12 weeks, Year, day panel, contrast test).
- Tests: step function; heatmap semantics; tap snapping; `dayDetail`; goal persistence; Timer layout at 360x640 with no overflow.
- Manual check:
  1. 360dp phone, largest font size: no overflow.
  2. TalkBack explore-by-touch on the grid, then ‹ › in the day panel.
  3. Year view opens at today.

Release 1.4: ambient sound with foreground service (L). Re-plan the service design first (see 3.2). Add `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, the Play Console declaration and the privacy policy permission list.

- Tests: the ambient rules in the controller.
- Manual check:
  1. Start focus with Rain, lock the screen (stops), unlock (resumes).
  2. Receive a call during focus. Sound should pause.
  3. Wait for the completion chime. Sound should duck or stop.

Release 1.5: Stats tabs, cycle history, insights (M-L)

- Scope: 3.3 UI and insights; weekly comparison.
- Tests: grouping cases; insight minimums; expand control semantics.
- Manual check:
  1. Complete a full 4-round cycle (use 5m/1m/5m) and check card totals.
  2. Change rounds mid-cycle and check the "Settings changed" note.
  3. Old rows still appear under their days.

Release 1.6: tag management (M)

- Tests: rename duplicate rejected; delete sets history tag to null; deleting the active tag falls back to another tag.
- Manual check:
  1. Rename a tag that has history. History shows the new name.
  2. Delete the active tag. The pill updates.

## 8. Risks and not verified

Risks:

- A failed migration crashes the app at launch. It uses only `ADD COLUMN` in a transaction and has a test, but test on a real device upgraded from 1.0.
- Any future query without the outcome filter over-counts.
- Ambient audio focus and headphone-unplug behaviour in audioplayers.
- Launch flash on Android 7–11 (API 24–30).
- `ExpansionTile` and `SegmentedBar` styling through `material_ui`.
- Heatmap cell semantics in Year view (use per-week nodes).
- Play Console foreground-service declaration if Phase B is chosen.
- App size grows by up to 2 MB.

Not verified:

- What `material_ui ^1.1.0` is. Assumed to re-export Flutter Material.
- Contents of `ProgressNotification.kt` and `MainActivity.kt`, and whether the progress notification is a foreground service (the manifest declares no service, so probably not).
- Contents of `res/values` and `res/values-night`.
- `allowBackup` and backup rules in `build.gradle` or other manifests.
- audioplayers 6.8: pause on focus loss, headphone unplug, gapless OGG looping on Android.
- Whether `UiModeManager.setApplicationNightMode` affects the launch screen.
- Whether Android freezes a backgrounded process that plays audio without a foreground service.
- Neighbouring heatmap step contrast (calculated, not in the docs).
- Contents of the 20 test files (only the list was seen).
- Line numbers in this document are approximate.

## 9. Questions for the product owner

Answered: Q1 = (b) foreground service now; Q2 = (a) completed only; Q5 = (b) allowBackup off; Q6 = (a) catch up. Q3 and Q4 use the lead's pick (see Owner decisions). The text below is kept for the options.

1. Ambient sound with the screen off? - Foreground service so it keeps playing (size L, new permissions, Play declaration).
2. Do stopped or skipped focus minutes count toward Today, heatmap and streak? - No. Store them, show only in cycle details. Recommended: keeps today's meaning and store screenshots unchanged.
3. Where do ambient sounds come from? - All from CC0 recordings
4. Daily goal? - Minutes stepper, 15m to 8h, default focus length × rounds until changed. Recommended.
5. Auto Backup versus the privacy policy? - Set `allowBackup="false"`. Users lose data when changing phones.
6. Auto-start while the phone is locked? - Catch up: the next interval starts at the previous one's end, and a second completion alarm is scheduled while the app is hidden. Recommended, done in 1.2 with the state machine changes.

## 10. Critical files

- `lib/features/timer/domain/pomodoro_state_machine.dart`
- `lib/core/database/app_database.dart`
- `lib/features/stats/data/stats_repository.dart`
- `lib/features/timer/presentation/timer_controller.dart`
- `lib/features/stats/presentation/stats_screen.dart`
