# UI Design Specification: Minimalist Focus & Pomodoro Timer

## 1. Design Philosophy & Visual Direction
- **Aesthetic:** Minimalist, dual-tone, OLED-first dark mode inspired by Todoist and TickTick—zero visual clutter, no drop shadows, and hairline structural dividers instead of heavy card elevations. A matching light theme follows the system setting.
- **Typography-First Hierarchy:** Oversized tabular figures anchor the timer screen so digits never shift horizontally as seconds tick down.
- **Cognitive Calm:** High-contrast primary controls paired with muted secondary surfaces keep peripheral distractions near zero during deep work intervals.
- **Offline & Zero-Friction:** Launch straight into the ready-to-start `Timer` screen without login walls, onboarding carousels, or ads.

---

## 2. Flutter Architecture & Folder Structure
Follow **Feature-First Clean Architecture** with strict separation between pure Dart domain logic, local persistence/platform adapters, and Flutter presentation widgets:

The main files:

```text
lib/
├── main.dart
├── app.dart
├── app_shell.dart                     # The three tabs; wires the features together
├── core/
│   ├── domain/
│   │   └── timer_models.dart          # SessionType, TimerStatus, WorkTag, FocusSessionRecord, TimerSettings
│   ├── theme/
│   │   ├── app_colors.dart            # Verified WCAG color tokens (dark + light ThemeExtension)
│   │   ├── app_typography.dart        # Text styles with tabular numerals
│   │   └── app_theme.dart             # Dark and light ThemeData from the same builder
│   ├── database/
│   │   ├── app_database.dart          # SQLite singleton, migrations, foreign keys
│   │   └── seed_data.dart             # Default preset tags
│   ├── platform/
│   │   ├── notification_service.dart  # Exact completion alarm/notification scheduling
│   │   ├── audio_service.dart         # Offline chime playback
│   │   └── wakelock_service.dart      # Keep-screen-awake wrapper during active timer
│   └── utils/
│       └── time_formatter.dart        # Tabular mm:ss and human duration formatting
├── features/
│   ├── timer/
│   │   ├── domain/
│   │   │   └── pomodoro_state_machine.dart # Pure Dart deterministic state machine
│   │   ├── data/
│   │   │   ├── timer_snapshot_repository.dart
│   │   │   └── tag_repository.dart
│   │   └── presentation/
│   │       ├── timer_controller.dart      # Coordinates UI ticker + DB + alarms
│   │       ├── timer_screen.dart
│   │       └── widgets/
│   │           ├── circular_timer_ring.dart # CustomPainter adaptive 200–320dp ring
│   │           └── tag_selector_sheet.dart
│   ├── stats/
│   │   ├── data/
│   │   │   └── stats_repository.dart      # Today, streak, 7-day chart, tag breakdown, history
│   │   └── presentation/
│   │       ├── stats_controller.dart
│   │       ├── stats_screen.dart
│   │       └── widgets/
│   │           ├── weekly_focus_chart.dart  # CustomPainter 7-day bar chart
│   │           └── session_history_tile.dart
│   └── settings/
│       ├── data/
│       │   └── settings_repository.dart   # Preferences wrapper
│       └── presentation/
│           ├── settings_controller.dart
│           └── settings_screen.dart
test/
└── features/
    └── timer/
        └── domain/
            └── pomodoro_state_machine_test.dart
```

### Layer Boundaries
- **Domain (`features/*/domain/` & `core/domain/`):** Pure Dart only—no `package:flutter/...` or platform plugins. All time inputs (`nowEpochMs`, `DateTime localNow`) are passed explicitly for deterministic testing.
- **Data & Platform (`features/*/data/` & `core/platform/`):** Handles SQLite queries, preference storage, notifications/alarms, chimes, and wake locks.
- **Presentation (`features/*/presentation/`):** Renders UI from state snapshots and delegates actions to controllers/state machine.

---

## 3. Color System & Verified WCAG 2.1 Contrast Ratios
All foreground/background pairs follow WCAG 2.1 contrast standards (`>= 4.5:1` for normal text, `>= 3.0:1` for large text `>= 24px` or bold `>= 18.67px` and non-text UI boundaries).

| Token | Hex | Role | Paired Surface | Contrast Ratio | WCAG Compliance |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `bg.canvas` | `#09090B` | Primary OLED screen background | — | — | Base Surface |
| `bg.surface` | `#141417` | Cards, inactive pills, bottom sheets | `#09090B` | ~1.12:1 (`1dp` border) | Structural |
| `bg.surfaceElevated` | `#1E1E24` | Active tab, pressed states, modals | `#09090B` | ~1.28:1 | Structural |
| `border.subtle` | `#27272A` | Hairline dividers, card outlines, ring track | `#09090B` | ~1.48:1 | Decorative Divider |
| `border.interactive` | `#63636B` | Unselected inputs, inactive chart bars | `#09090B` / `#141417` | **3.34:1** / **3.09:1** | Passes AA UI (`>= 3.0:1`) |
| `text.primary` | `#FAFAFA` | Timer digits, headings, primary labels | `#09090B` / `#141417` | **19.1:1** / **17.4:1** | Passes AAA (`>= 7.0:1`) |
| `text.secondary` | `#A1A1AA` | Subtitles, inactive tabs, timestamps | `#09090B` / `#141417` | **7.7:1** / **7.0:1** | Passes AAA (`>= 7.0:1`) |
| `text.muted` | `#71717A` | Disabled states & large watermarks only | `#09090B` | **4.1:1** | **Large Text Only (`>= 24px`)** |
| `accent.focus` | `#F4F4F5` | Primary `Start` fill, active Focus ring | `#09090B` | **18.1:1** | Passes AAA UI (`>= 3.0:1`) |
| `accent.focusOnFill` | `#09090B` | Text/icon inside `accent.focus` button | `#F4F4F5` | **18.1:1** | Passes AAA (`>= 7.0:1`) |
| `accent.break` | `#38BDF8` | Active Break ring, break highlights | `#09090B` / `#141417` | **9.7:1** / **8.8:1** | Passes AAA (`>= 7.0:1`) |
| `accent.breakOnFill` | `#09090B` | Text/icon inside solid `accent.break` fill | `#38BDF8` | **9.7:1** | Passes AAA (`>= 7.0:1`) |
| `status.danger` | `#F87171` | Delete session action & destructive prompts | `#09090B` / `#141417` | **7.2:1** / **6.5:1** | Passes AA+ (`>= 4.5:1`) |

### Strict Contrast Rules
1. Never use `text.muted` (`#71717A`) on `bg.surface` (`#141417`) for body text (~3.7:1). Always use `text.secondary` (`#A1A1AA`, **7.0:1**).
2. Avoid pure `#FFFFFF` on `#09090B` to prevent OLED halation/bloom. Use `#FAFAFA` (`19.1:1`).

### Light Theme
The theme is the user's choice in Settings > Appearance: `Dark`, `Light` or `System` (default, follows the phone). Widgets read tokens through `AppColors.of(context)`, never a fixed palette. Same roles, light values:

| Token | Hex | Paired Surface | Contrast Ratio |
| :--- | :--- | :--- | :--- |
| `bg.canvas` | `#FFFFFF` | — | — |
| `bg.surface` | `#F4F4F5` | `#FFFFFF` | ~1.10:1 (`1dp` border) |
| `bg.surfaceElevated` | `#FFFFFF` | `#F4F4F5` | Structural |
| `border.subtle` | `#E4E4E7` | `#FFFFFF` | ~1.27:1 |
| `border.interactive` | `#85858E` | `#FFFFFF` / `#F4F4F5` | **3.66:1** / **3.33:1** |
| `text.primary` | `#18181B` | `#FFFFFF` / `#F4F4F5` | **17.7:1** / **16.1:1** |
| `text.secondary` | `#52525B` | `#FFFFFF` / `#F4F4F5` | **7.7:1** / **7.0:1** |
| `text.muted` | `#71717A` | `#FFFFFF` | **4.8:1** (large text only) |
| `accent.focus` | `#18181B` | `#FFFFFF` | **17.7:1** |
| `accent.focusOnFill` | `#FAFAFA` | `#18181B` | **17.0:1** |
| `accent.break` | `#0369A1` | `#FFFFFF` / `#F4F4F5` | **5.9:1** / **5.4:1** (AA) |
| `accent.breakOnFill` | `#FFFFFF` | `#0369A1` | **5.9:1** |
| `status.danger` | `#B91C1C` | `#FFFFFF` / `#F4F4F5` | **6.5:1** / **5.9:1** |

- The neutral preset tag color (`#F4F4F5`) is drawn with `accent.focus` so it stays visible on light surfaces.
- Status and navigation bar icons switch brightness with the theme; the Android launch window uses `bg.canvas` of the active theme (`values` / `values-night`).

---

## 4. Typography Scale & Rules
Use a clean sans-serif typeface (such as **Inter** or system **Roboto**) with tabular lining figures (`tnum` / `FontFeature.tabularFigures()`) enabled on all changing numbers.

| Style Token | Size / Line Height | Weight | Tracking & Features | Usage |
| :--- | :--- | :--- | :--- | :--- |
| `display.timer` | `64sp` / `72sp` | `600` (SemiBold) | `tnum`, `-1.5sp` | Center countdown (`25:00`) |
| `heading.screen` | `22sp` / `28sp` | `600` (SemiBold) | `-0.3sp` | Top screen titles (`Stats`, `Settings`) |
| `heading.section` | `14sp` / `20sp` | `600` (SemiBold) | `+0.8sp`, Uppercase | Group headers (`DURATIONS`, `BEHAVIOR`) |
| `body.primary` | `16sp` / `24sp` | `500` (Medium) | Normal | Row titles, primary labels |
| `body.secondary` | `14sp` / `20sp` | `400` (Regular) | Normal | Subtitles, timestamps, descriptions |
| `label.pill` | `13sp` / `18sp` | `500` (Medium) | `+0.2sp` | Mode pills (`Focus`, `Short Break`), tags |
| `caption.mono` | `12sp` / `16sp` | `500` (Medium) | `tnum` | Cycle counter (`ROUND 1 OF 4`), chart labels |

---

## 5. Spacing, Layout Grid & Touch Targets
- **Base Grid:** `4dp` unit system (`4, 8, 12, 16, 20, 24, 32, 48`).
- **Screen Margins:** `20dp` horizontal padding across screens.
- **Cards:** `16dp` internal padding, `12dp` corner radius, `1dp` solid `border.subtle` (`#27272A`) stroke, zero drop shadows.
- **Touch Targets:** Minimum `48dp × 48dp` interactive hit box on all buttons, pills, switches, and delete triggers, with at least `8dp` spacing between adjacent targets.
- **Navigation Bar:** Persistent bottom bar (`64dp` height + system inset, `bg.canvas` background, `1dp` top `border.subtle` border) with 3 tabs: **Timer**, **Stats**, and **Settings**. Active tab uses a filled icon and `text.primary`; inactive tabs use outlined icons and `text.secondary`. No ripple.

---

## 6. Screen-by-Screen Specifications

### Screen 1: Timer (Home)
1. **Top Mode Segmented Control (`48dp` height, `bg.surface`, `12dp` radius):** Three tabs (`Focus`, `Short Break`, `Long Break`). Active tab uses `bg.surfaceElevated`, `1dp` `border.interactive`, and `text.primary`; the active indicator slides between tabs (`250ms`, ease-out) with no ripple. While the timer runs the bar is disabled and unselected labels use `border.interactive`. This shared `SegmentedBar<T>` (optional icon per tab) is also used for the theme choice.
2. **Active Tag Selector (`48dp` touch target, `16dp` below mode bar):** In one row with a `48dp` headphones button on its right (`Icons.headphones` when a focus sound is chosen, outlined when not; label `Focus sound: Rain. Change`; opens the sound sheet). Pill (`bg.surface`, `1dp` `border.subtle`, `999dp` radius) displaying an `8dp` tag dot, tag label, and chevron. Below it (`8dp` gap) a `caption.mono` goal line, `Today 1h 15m of 1h 40m`, with `· Goal met` added once reached (words, not colour). The ring-size height budget includes this row. While the timer runs the pill is disabled (no chevron; TalkBack says to pause first). Paused or idle, it opens a bottom sheet with `No tag`, preset tags (`Deep Work`, `Coding`, `Study`, `Reading`), `+ New Tag` and `Manage Tags`. `Manage Tags` opens a second sheet: one row per tag (dot, name, `48dp` edit and delete buttons). Edit reuses the new-tag dialog (name and colour; a name used by another tag is refused, ignoring case). Delete asks first; its sessions stay in history as `No tag`. Deleting the active tag selects the first remaining tag, or `No tag` if none are left. Preset tags can be edited and deleted too. Picking another tag while a focus is paused with time run asks `Switch to Study?` (`Your 3m session will be saved with Coding. A new session is ready with Study.`; buttons `Cancel` and `Switch`). `Switch` saves the time so far under the old tag and leaves a new full-length focus ready, with the new tag, in the same round. `New Tag` creates the tag and then goes through the same question.
3. **Hero Circular Progress Ring (adaptive, `200–320dp` square; reference size `260dp`):**
   - Size: the largest square that fits the content width and the height left by the other controls, capped at `320dp`. Width is a hard limit; below `200dp` of available height the screen scrolls instead of shrinking further.
   - Layout: mode bar and tag pill stay at the top; ring and controls are vertically centered in the remaining space.
   - `display.timer` is specified at the `260dp` reference size and scales proportionally with the ring.
   - Track: `6dp` stroke in `border.subtle` (`#27272A`).
   - Progress arc: `6dp` rounded-cap stroke in `accent.focus` (`#F4F4F5`) during Focus and `accent.break` (`#38BDF8`) during Break.
   - Center stack: `display.timer` countdown (`25:00`) in `text.primary` and `caption.mono` round label in `text.secondary`: `ROUND 1 OF 4` in focus, `NEXT: ROUND 2 OF 4` in a short break, `CYCLE DONE · NEXT: ROUND 1` in a long break. The TalkBack label follows.
4. **Controls (`32dp` below ring):**
   - Left `Reset interval` while an interval is in progress, `Start over` (back to round 1, asks first) when the interval is at its full length (`48dp × 48dp` circle, `bg.surface`, `1dp` `border.subtle`). Tooltip and TalkBack text follow the label. `Skip` on a focus that ran 1 minute or more shows a SnackBar: `Focus skipped · 18m saved` (the time counts in Stats).
   - Center primary pill (`148dp × 56dp`, `999dp` radius): solid `accent.focus` with `accent.focusOnFill` label when idle/paused; switches to `bg.surfaceElevated` with `1dp` `border.interactive` and `text.primary` label (`Pause`) while running.
   - Right `Skip` (`48dp × 48dp` circle, `bg.surface`, `1dp` `border.subtle`).

### Screen 2: Stats & History
Under the `Stats` title, an `Overview | History` `SegmentedBar`. Overview holds items 1 to 5; History holds item 6.
1. **Top KPI Strip:** Three equal cards (`Focus today` duration, `Sessions today` focus sessions that ran, `Streak` days). Focus time counts whether the session finished, was stopped or was skipped with tabular figures. Section titles (`FOCUS DAYS`, `LAST 7 DAYS`, `BY TAG`, `INSIGHTS`) are TalkBack headings. Stats reload when a session is recorded, when the app resumes and when the tab opens.
2. **Focus Heatmap Card (below the KPIs; `FOCUS DAYS`):** `12 weeks | Year` `SegmentedBar`, then a grid of week columns (Monday first) with `Mon`, `Wed`, `Fri` row labels and month names (skipped within `3` columns of the previous one).
   - `12 weeks` fills the card (about `19–24dp` cells, `3dp` gaps). `Year` is `53` columns of `12dp` cells in a horizontal scroll that opens at today; the page never scrolls sideways.
   - Level against the daily goal, neutral tokens only: `0` no fill and `1dp` `border.subtle` outline; `1` (under `50%`) `border.interactive`; `2` (`50–99%`) `text.secondary`; `3` (goal met) `text.primary` plus a `3dp` `bg.surface` centre dot. The dot, the legend (`0 · <50m · 50m+ · 1h 40m goal`) and the day text mean colour is never the only cue.
   - Neighbouring steps differ by at least `2:1` (tested in `app_colors_test.dart`). Dark: `border.interactive` `3.09:1`, `text.secondary` `7.0:1`, `text.primary` `17.4:1` on `bg.surface`. Light: `3.33:1`, `7.0:1`, `16.1:1`.
   - Today has a `1dp` `text.secondary` outline and the selected day a `2dp` `text.primary` outline, both drawn just outside the cell.
   - Cells are below `48dp`: a tap snaps to the nearest cell (never a future day), and the day panel's `Previous day` / `Next day` buttons (`48dp`) step one day so precise tapping is never needed. TalkBack reads each cell (`Tue, Dec 2: 3 hours 20 minutes, 8 sessions, goal met`) but cells have no tap action; the Year view has one node per week.
   - Summary line: `46 active days · Best: Tue, Dec 2 (3h 20m) · Longest streak 12d`; with no data, `Your focus days will fill in here.`
   - Day panel under the grid: `‹  Tue, Dec 2 · 3h 20m · 8 sessions  ›` (today by default), then that day's sessions as history rows.
3. **7-Day Focus Bar Chart Card (`180dp` height):** Vertical bars (`16dp` width, `4dp` top radius) for the last 7 days ending today (rolling, not `Mon–Sun`); today uses `accent.focus` and a `600` weight label (not colour alone), prior days use `border.interactive` (`#63636B`, `3.34:1` UI contrast), zero-minute days render a `4dp` dot, plus a dashed daily target line.
4. **Tag Breakdown Strip:** Segmented horizontal bar (`8dp` height, `4dp` radius) and percentage legend per tag.
5. **Insights Card (`INSIGHTS`, last on Overview):** up to `3` plain sentences, each hidden until it has enough data (3 complete cycles, 10 intervals, or 14 days, as noted per line). Order: week against week, average cycle length, finish rate, busiest hours, best weekday, skipped breaks, wait before focus, paused time, usual round count. Hidden entirely when none qualify.
6. **History Tab (last 30 days, newest day first):** Day headers (`Today`, `Yesterday`, date). Each cycle is a card (`bg.surface`, `1dp` `border.subtle`, `12dp` radius, an `ExpansionTile`):
   - Header `Cycle · 4 of 4 rounds` with the focus time on the right (`1h 40m focus`). A cycle is listed under the day it started. Each Reset interval or Start over opens a new cycle.
   - One line: `9:02 AM–11:43 AM · Breaks 32m`.
   - Expanded: one row per interval (tag dot for focus, `Round 2 · Focus · Coding`, start–end, then the duration or `Skipped at 3m` / `Stopped at 12m` as text) with a `48dp` delete button.
   - Footer: `Showing the last 30 days. Tap a day on the heatmap for older days.` The delete dialog names the interval (`Delete 25m Coding session (9:00 AM)?`, `Delete skipped short break (9:30 AM)?`; buttons `Delete` and `Keep`). With no rows, one card shows `No focus sessions yet` and a `Start focusing` button that opens the Timer tab.

### Screen 3: Settings
Grouped list cards (`bg.surface`, `1dp` `border.subtle`, `12dp` radius, `>= 56dp` row height):
- **Intervals:** `Focus Duration` (`5–90m`, default `25m`), `Short Break` (`1–30m`, default `5m`), `Long Break` (`5–60m`, default `15m`), `Rounds per Cycle` (`2–8`, default `4`). A note below says `Changes apply from the next interval.`
- **Daily Goal:** `Daily Goal` stepper (`15m–8h`, steps of `15m`). Until changed it equals focus length × rounds. It drives the heatmap levels, the 7-day chart target line and the Timer goal line.
- **Automation & Display:** `Auto-start Breaks`, `Auto-start Focus`, `Keep Screen Awake` (while timer runs).
- **Feedback:** `Completion Chime` (`Soft Bell`, `Woodblock`, `Digital Pulse`, `None`; a tap selects and previews) and `Haptic Feedback`. `Alerts on Time` (`Off: end alerts can be late. Tap to allow`) shows only while the system "Alarms & reminders" permission is off; a tap opens that system screen, and the row is checked again when the app returns.
- **Focus Sound:** `Background Sound` (`Rain`, `Stream`, `Forest`, `Wind`, `None`; a tap selects and previews about 5 s; the sheet says `Plays during focus, also with the screen off. Pauses other audio.` and scrolls on short phones) and `Sound Volume` (`10–100%`, steps of `10`, default `50`; hidden when `None`). The sound plays only during a running Focus interval, keeps playing with the screen off or the app swiped away, and stops at the interval's end, on pause, reset, skip, headphone unplug, or when another app takes audio. A call pauses it; a short notification sound lowers it. Android 12+ may refuse to start it while the app is hidden, so a focus auto-started while the phone is locked can be silent; a resume from the widget or notification tries to start it. Playback is a native foreground service that reuses the progress notification.
- **Appearance:** `SegmentedBar` with `Dark`, `Light`, `System` (icon and label, `48dp`; TalkBack reads `Dark theme`, `Light theme`, `System theme`).

---

### Widget and notification buttons
- **Notification:** the ongoing progress notification has one action: `Pause` while running, `Resume` while paused. It is a broadcast, so no screen opens.
- **Home screen widget:** 3x1 by default, 2x1 at least, resizable. One small line (`Paused · Focus · Round 2 of 4`, `Ready · …`, `Up next · …`; the state shows only when not running), the time at 32sp with tabular numerals, and one 48dp round button. Running: outlined `Pause`. Paused: filled `Resume`. Idle or completed: filled `Start`. Fresh install: `Open Pomodoro to start`. A break shows the time in `accent.break`.
- **Colours:** the same tokens as §3, in the app's Dark, Light or System setting (`widget_*` drawables, `TimerWidget.Palette`). Buttons have content descriptions (`Pause timer`, `Resume timer`, `Start timer`); the time is not a live region, so TalkBack never reads ticks.
- **Start** from the widget runs only after the notification permission prompt was shown once in the app; before that it opens the app.

## 7. Motion & Accessibility Requirements
- **Reduced Motion:** Respect `MediaQuery.disableAnimationsOf(context)` and snap progress/color changes immediately when animations are disabled.
- **Screen Readers (TalkBack):** Never announce per-second ticks. Announce only state changes (e.g., `"Focus timer started"`, `"Focus session complete"`) through a 1-pixel live region on the Timer screen, not announcement events (Android deprecated those), and provide explicit labels on icon-only controls (`Reset interval` or `Start over`, `Skip`, `Delete`).