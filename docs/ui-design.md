# UI Design Specification: Minimalist Focus & Pomodoro Timer

## 1. Design Philosophy & Visual Direction
- **Aesthetic:** The look of the owner's Nudge app: one blue accent on plain grey surfaces, flat lists with hairlines, no drop shadows. Colour always has a meaning. Dark and light themes, following the system setting by default.
- **Typography-First Hierarchy:** Oversized tabular figures anchor the timer screen so digits never shift horizontally as seconds tick down.
- **Cognitive Calm:** While the timer runs, the mode bar loses its track and the button turns into a quiet outline, so only the ring stands out.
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
│   │   ├── app_motion.dart            # Durations and curve of every animation
│   │   └── app_theme.dart             # Dark and light ThemeData from the same builder
│   ├── database/
│   │   ├── app_database.dart          # SQLite singleton, migrations, foreign keys
│   │   └── seed_data.dart             # Default preset tags
│   ├── platform/
│   │   ├── notification_service.dart  # Exact completion alarm/notification scheduling
│   │   ├── audio_service.dart         # Offline chime playback
│   │   ├── wakelock_service.dart      # Keep-screen-awake wrapper during active timer
│   │   └── haptics.dart               # One light vibration for each tap
│   ├── widgets/                       # Shared widgets: segmented bar, dialog frame, tab pages, swipe steps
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

| Token | Dark | Light | Role | Lowest contrast (dark / light) |
| :--- | :--- | :--- | :--- | :--- |
| `bg.canvas` | `#18191C` | `#F3F4F6` | Screens | - |
| `bg.surface` | `#242529` | `#FFFFFF` | Bottom bar, cards, stats bands, sheets, dialogs, snackbar | - |
| `border.subtle` | `#37393F` | `#E4E6EA` | Hairlines, fill of the round buttons, tag pill and title tags | - |
| `border.interactive` | `#858993` | `#82868F` | Outlines of what can be tapped, drag handle, earlier days in the chart | **4.37:1** / **3.32:1** |
| `text.primary` | `#F5F6F8` | `#17181C` | Timer digits, titles, labels, icons, text buttons | **14.2:1** / **16.1:1** |
| `text.secondary` | `#C2C5CC` | `#52555D` | Subtitles, tabs not selected, timestamps, `Cancel` | **8.9:1** / **6.8:1** |
| `text.muted` | `#ABAEB7` | `#5E626B` | What cannot be tapped now | **6.9:1** / **5.5:1** |
| `accent` | `#1F6FEB` | `#1F6FEB` | What is selected, focus ring, `Start` | **3.30:1** / **4.21:1** |
| `accent.onFill` | `#FFFFFF` | `#FFFFFF` | Text and icon on `accent` | **4.63:1** |
| `accent.soft` | `#122B52` | `#DBE8FF` | Track under the accent: segmented bar, focus ring | - |
| `accent.strong` | `#B9D4FF` | `#0B2F73` | Heatmap days that met the goal | **10.2:1** / **11.4:1** |
| `accent.break` | `#2CC768` | `#149A44` | Break ring, time of a break in the widget | **6.9:1** / **3.33:1** |
| `accent.breakSoft` | `#0F5230` | `#CDF4D8` | Track of the break ring | - |
| `status.danger` | `#FF8F8A` | `#C8141E` | Delete, destructive prompts, errors | **7.0:1** / **5.3:1** |

The contrast is the lower one of `bg.canvas` and `bg.surface`. `test/core/theme/app_colors_test.dart` checks it.

### Rules
1. `accent` is the same in both themes (user choice). It is only for fills, bars and outlines, never for text or thin icons, as no single shade is easy to read in both themes. Text buttons and the selected tab are in `text.primary`.
2. `accent.break` is for shapes and large text only.
3. Disabled text is `text.muted` and still meets 4.5:1.
4. The theme is the user's choice in Settings > Appearance: `Dark`, `Light` or `System` (default, follows the phone). Widgets read tokens through `AppColors.of(context)`, never a fixed palette. A change of theme blends every colour.
5. The neutral preset tag colour (`#F4F4F5`) is drawn with `text.primary` so it stays visible on light surfaces.
6. Status and navigation bar icons switch brightness with the theme; the Android launch window uses `bg.canvas` of the active theme (`values` / `values-night`).

---

## 4. Typography Scale & Rules
The system font in its default weight (`400`), with tabular lining figures (`tnum` / `FontFeature.tabularFigures()`) on all changing numbers. Only the tabs of Stats (`500`) and the name of today in the chart (`600`) are heavier.

| Style Token | Size / Line Height | Tracking & Features | Usage |
| :--- | :--- | :--- | :--- |
| `display.timer` | `64sp` / `72sp` | `tnum`, `-1.5sp` | Center countdown (`25:00`) |
| `heading.screen` | `22sp` / `28sp` | Normal | Screen titles, today's figures |
| `heading.section` | `14sp` / `20sp` | `+0.8sp`, Uppercase | Group headers (`INTERVALS`) |
| `body.primary` | `15sp` / `22sp` | Normal | Rows, values, buttons, dialog titles |
| `body.secondary` | `13sp` / `18sp` | Normal | Subtitles, timestamps, descriptions |
| `label.pill` | `13sp` / `18sp` | `+0.2sp` | Segmented bar, tag pill |
| `caption.mono` | `12sp` / `16sp` | `tnum` | Round label, goal line, chart labels |
| `label.tab` | `11sp` | Normal | Bottom bar |

---

## 5. Spacing, Layout Grid & Touch Targets
- **Base Grid:** `4dp` unit system (`4, 8, 12, 16, 20, 24, 32, 48`).
- **Screen Margins:** `16dp` horizontal padding across screens. Cards of History start `8dp` from the edge.
- **Corners:** `16dp` for everything (`AppTheme.corners`). Round buttons are circles, the tag pill has fully round ends.
- **Cards:** `bg.surface`, no outline, no shadow. Only in History. Settings rows are flat, with a `0.5dp` hairline below.
- **Touch Targets:** Minimum `48dp × 48dp` interactive hit box on all buttons, pills, switches, and delete triggers, with at least `8dp` spacing between adjacent targets.
- **Navigation Bar:** Persistent bottom bar (`60dp` height + system inset, `bg.surface` background, `1dp` top `border.subtle` border) with 3 tabs: **Timer**, **Stats**, and **Settings**. Active tab uses a filled icon and `text.primary`; inactive tabs use outlined icons and `text.secondary`. Icon, label and the screen above fade together (`TabDestination`, `FadeOnChange`).
- **No ripple** on any tap. Each tap, and each swipe that takes a step, gives one light vibration (`haptic()`), unless `Haptic Feedback` is off.
- **Dialogs** (`DialogFrame`): centered title, content, then `Cancel` in `text.secondary` and the main action in `text.primary`, split by hairlines. A destructive action is in `status.danger`.

---

## 6. Screen-by-Screen Specifications

### Screen 1: Timer (Home)
1. **Top Mode Segmented Control (`48dp` height, `accent.soft` track, `16dp` radius):** Three tabs (`Focus`, `Short Break`, `Long Break`). One solid `accent` indicator with an `accent.onFill` label slides between tabs. While the timer runs the bar is disabled: its track fades away and unselected labels use `text.muted`. This shared `SegmentedBar<T>` (optional icon per tab) is also used for the theme choice.
2. **Active Tag Selector (`48dp` touch target, `16dp` below mode bar):** In one row with a `48dp` headphones button on its right (`Icons.headphones` when a focus sound is chosen, outlined when not; label `Focus sound: Rain. Change`; opens the sound sheet). Pill (`border.subtle` fill, `999dp` radius) displaying an `8dp` tag dot, tag label, and chevron. Below it (`8dp` gap) a `caption.mono` goal line, `Today 1h 15m of 1h 40m`, with `· Goal met` added once reached (words, not colour). The ring-size height budget includes this row. While the timer runs the pill is disabled (no chevron; TalkBack says to pause first). Paused or idle, it opens a bottom sheet with `No tag`, preset tags (`Deep Work`, `Coding`, `Study`, `Reading`), `+ New Tag` and `Manage Tags`. `Manage Tags` opens a second sheet: one row per tag (dot, name, `48dp` edit and delete buttons). Edit reuses the new-tag dialog (name and colour; a name used by another tag is refused, ignoring case). Delete asks first; its sessions stay in history as `No tag`. Deleting the active tag selects the first remaining tag, or `No tag` if none are left. Preset tags can be edited and deleted too. Picking another tag while a focus is paused with time run asks `Switch to Study?` (`Your 3m session will be saved with Coding. A new session is ready with Study.`; buttons `Cancel` and `Switch`). `Switch` saves the time so far under the old tag and leaves a new full-length focus ready, with the new tag, in the same round. `New Tag` creates the tag and then goes through the same question.
3. **Hero Circular Progress Ring (adaptive, `200–320dp` square; reference size `260dp`):**
   - Size: the largest square that fits the content width and the height left by the other controls, capped at `320dp`. Width is a hard limit; below `200dp` of available height the screen scrolls instead of shrinking further.
   - Layout: mode bar and tag pill stay at the top; ring and controls are vertically centered in the remaining space.
   - `display.timer` is specified at the `260dp` reference size and scales proportionally with the ring.
   - Track: `10dp` stroke in `accent.soft` during Focus and `accent.breakSoft` during Break.
   - Progress arc: `10dp` rounded-cap stroke in `accent` during Focus and `accent.break` during Break (green, user choice). The colours blend when the mode changes, and the new countdown fades in.
   - Center stack: `display.timer` countdown (`25:00`) in `text.primary` and `caption.mono` round label in `text.secondary`: `ROUND 1 OF 4` in focus, `NEXT: ROUND 2 OF 4` in a short break, `CYCLE DONE · NEXT: ROUND 1` in a long break. The TalkBack label follows.
4. **Controls (`32dp` below ring):**
   - Left `Reset interval` while an interval is in progress, `Start over` (back to round 1, asks first) when the interval is at its full length (`48dp × 48dp` circle, `border.subtle` fill). Tooltip and TalkBack text follow the label. `Skip` on a focus that ran 1 minute or more shows a SnackBar: `Focus skipped · 18m saved` (the time counts in Stats).
   - Center primary button (`148dp × 56dp`, `16dp` radius): solid `accent` with `accent.onFill` label when idle/paused; blends to `bg.surface` with `1dp` `border.interactive` and `text.primary` label (`Pause`) while running.
   - Right `Skip` (`48dp × 48dp` circle, `border.subtle` fill).

### Screen 2: Stats & History
Under the `Stats` title, a tab bar with `Overview` and `History` and an `accent` underline. A swipe opens the other tab, and each tab keeps its scroll position (`TabPages`). Overview holds items 1 to 5, each a full-width band on `bg.surface` with an `8dp` gap above it, an icon on the left and its title in a small tag in the middle (`StatsPanel`); History holds item 6.
1. **Top KPI Strip:** One band with three equal figures (`Focus today` duration, `Sessions today` focus sessions that ran, `Streak` days). Focus time counts whether the session finished, was stopped or was skipped with tabular figures. Section titles (`Focus days`, `Last 7 days`, `By tag`, `Insights`) are TalkBack headings. Stats reload when a session is recorded, when the app resumes and when the tab opens.
2. **Focus Heatmap Band (below the KPIs; `Focus days`):** `12 weeks | Year` `SegmentedBar`, then a grid of week columns (Monday first) with `Mon`, `Wed`, `Fri` row labels and month names (skipped within `3` columns of the previous one).
   - `12 weeks` fills the card (about `19–24dp` cells, `3dp` gaps). `Year` is `53` columns of `12dp` cells in a horizontal scroll that opens at today; the page never scrolls sideways.
   - Level against the daily goal, in shades of the accent: `0` no fill and `1dp` `border.subtle` outline; `1` (under `50%`) `accent.soft` with a `1dp` `accent` outline; `2` (`50–99%`) `accent`; `3` (goal met) `accent.strong` plus a `3dp` `bg.surface` centre dot. The outline, the dot, the legend (`0 · <50m · 50m+ · 1h 40m goal`) and the day text mean colour is never the only cue.
   - Neighbouring fills differ by at least `2:1` (tested in `app_colors_test.dart`). Dark: **3.0:1**, **3.1:1**. Light: **3.7:1**, **2.7:1**.
   - Today has a `1dp` `text.secondary` outline and the selected day a `2dp` `text.primary` outline, both drawn just outside the cell.
   - Cells are below `48dp`: a tap snaps to the nearest cell (never a future day), and the day panel's `Previous day` / `Next day` buttons (`48dp`) step one day so precise tapping is never needed. TalkBack reads each cell (`Tue, Dec 2: 3 hours 20 minutes, 8 sessions, goal met`) but cells have no tap action; the Year view has one node per week.
   - Summary line: `46 active days · Best: Tue, Dec 2 (3h 20m) · Longest streak 12d`; with no data, `Your focus days will fill in here.`
   - Day panel under the grid: `‹  Tue, Dec 2 · 3h 20m · 8 sessions  ›` (today by default), then that day's sessions as history rows. A swipe over the panel steps one day too.
3. **7-Day Focus Bar Chart Band (`180dp` height):** Vertical bars (`16dp` width, round tops) for the last 7 days ending today (rolling, not `Mon–Sun`); today uses `accent` and a `600` weight label (not colour alone), prior days use `border.interactive`, zero-minute days render a `4dp` dot, plus a dashed daily target line with `Target 1h 40m` below the chart. Bars move to a new height when the data changes.
4. **Tag Breakdown Strip:** Segmented horizontal bar (`8dp` height, `4dp` radius) and percentage legend per tag.
5. **Insights Band (`Insights`, last on Overview):** up to `3` plain sentences, each hidden until it has enough data (3 complete cycles, 10 intervals, or 14 days, as noted per line). Order: week against week, average cycle length, finish rate, busiest hours, best weekday, skipped breaks, wait before focus, paused time, usual round count. Hidden entirely when none qualify.
6. **History Tab (last 30 days, newest day first):** Day headers (`Today`, `Yesterday`, date). Each cycle is a card (`bg.surface`, `16dp` radius, an `ExpansionTile`):
   - Header `Cycle · 4 of 4 rounds` with the focus time on the right (`1h 40m focus`). A cycle is listed under the day it started. Each Reset interval or Start over opens a new cycle.
   - One line: `9:02 AM–11:43 AM · Breaks 32m`.
   - Expanded: one row per interval (tag dot for focus, `Round 2 · Focus · Coding`, start–end, then the duration or `Skipped at 3m` / `Stopped at 12m` as text) with a `48dp` delete button.
   - Footer: `Showing the last 30 days. Tap a day on the heatmap for older days.` The delete dialog names the interval (`Delete 25m Coding session (9:00 AM)?`, `Delete skipped short break (9:30 AM)?`; buttons `Delete` and `Keep`). With no rows, one card shows `No focus sessions yet` and a `Start focusing` button that opens the Timer tab.

### Screen 3: Settings
Flat rows under section headers (`RowFrame`: `22dp` outlined icon, label, value or control on the right, `0.5dp` hairline below, `>= 52dp` row height). A row that comes or goes (`Alerts on Time`, `Sound Volume`) grows in and shrinks away (`Reveal`). The choices in a sheet have a radio circle.
- **Intervals:** `Focus Duration` (`5–90m`, default `25m`), `Short Break` (`1–30m`, default `5m`), `Long Break` (`5–60m`, default `15m`), `Rounds per Cycle` (`2–8`, default `4`). A note below says `Changes apply from the next interval.`
- **Daily Goal:** `Daily Goal` stepper (`15m–8h`, steps of `15m`). Until changed it equals focus length × rounds. It drives the heatmap levels, the 7-day chart target line and the Timer goal line.
- **Automation & Display:** `Auto-start Breaks`, `Auto-start Focus`, `Keep Screen Awake` (while timer runs).
- **Feedback:** `Completion Chime` (`Soft Bell`, `Woodblock`, `Digital Pulse`, `None`; a tap selects and previews) and `Haptic Feedback` (one switch for the vibration on taps and at the end of a session). `Alerts on Time` (`Off: end alerts can be late. Tap to allow`) shows only on Android 12, while the system "Alarms & reminders" permission is off (newer versions always allow exact alarms); a tap opens that system screen, and the row is checked again when the app returns.
- **Focus Sound:** `Background Sound` (`Rain`, `Stream`, `Forest`, `Wind`, `None`; a tap selects and previews about 5 s; the sheet says `Plays during focus, also with the screen off. Pauses other audio.` and scrolls on short phones) and `Sound Volume` (`10–100%`, steps of `10`, default `50`; hidden when `None`). The sound plays only during a running Focus interval, keeps playing with the screen off or the app swiped away, and stops at the interval's end, on pause, reset, skip, headphone unplug, or when another app takes audio. A call pauses it; a short notification sound lowers it. Android 12+ may refuse to start it while the app is hidden, so a focus auto-started while the phone is locked can be silent; a resume from the widget or notification tries to start it. Playback is a native foreground service that reuses the progress notification.
- **Appearance:** `SegmentedBar` with `Dark`, `Light`, `System` (icon and label, `48dp`; TalkBack reads `Dark theme`, `Light theme`, `System theme`).
- **Privacy:** `Share Usage Data` (`Feature use and crash reports, sent to PostHog`; off until the user agrees) and `Privacy Policy` (`Open`; opens the browser). Until the user has answered, the app asks `Share usage data?` at launch, over the Timer: what is sent, to whom and where, an underlined `Privacy Policy` link (`48dp`), then `No thanks` and `Share`. Closing the dialog counts as no.

---

### Widget and notification buttons
- **Notification:** the ongoing progress notification has one action: `Pause` while running, `Resume` while paused. It is a broadcast, so no screen opens.
- **Home screen widget:** 3x1 by default, 2x1 at least, resizable. One small line (`Paused · Focus · Round 2 of 4`, `Ready · …`, `Up next · …`; the state shows only when not running), the time at 32sp with tabular numerals, and one 48dp round button. Running: outlined `Pause`. Paused: filled `Resume`. Idle or completed: filled `Start`. Fresh install: `Open Pomodoro to start`. A break shows the time in `accent.break`.
- **Colours:** the same tokens as §3, in the app's Dark, Light or System setting (`widget_*` drawables, `TimerWidget.Palette`). Buttons have content descriptions (`Pause timer`, `Resume timer`, `Start timer`); the time is not a live region, so TalkBack never reads ticks.
- **Start** from the widget runs only after the notification permission prompt was shown once in the app; before that it opens the app.

## 7. Motion & Accessibility Requirements
- **Motion only answers a tap or a change of data.** Nothing plays on its own. Durations and the curve are in `core/theme/app_motion.dart`: `fade` (`150ms`) for a colour or icon that changes in place, `slide` (`250ms`) for anything that moves, grows or is replaced, both ease-out.
- **Swipes** (`SwipeSteps`): left is next, right is previous. The content follows the finger a little, and hardly moves where there is no step.
- **Reduced Motion:** Respect `MediaQuery.disableAnimationsOf(context)` (through `AppMotion.of`) and snap progress/color changes immediately when animations are disabled.
- **Screen Readers (TalkBack):** Never announce per-second ticks. Announce only state changes (e.g., `"Focus timer started"`, `"Focus session complete"`) through a 1-pixel live region on the Timer screen, not announcement events (Android deprecated those), and provide explicit labels on icon-only controls (`Reset interval` or `Start over`, `Skip`, `Delete`).