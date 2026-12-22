# Database Schema & Timer State Machine

## 1. Local Persistence Architecture
- **100% Offline-First:** All data is stored locally on device using SQLite (`sqflite`) for relational entities (`tags`, `focus_sessions`, `timer_snapshot`) and a lightweight key-value store (`shared_preferences`) for user settings.
- **Foreign Keys:** Enable `PRAGMA foreign_keys = ON;` whenever opening the database connection.
- **Write Discipline:** Persist `timer_snapshot` only on state transitions (`startOrResume`, `pause`, `reset`, `skip`, `complete`, `selectSessionType`, `selectTag`, `selectTagAndSplit`), never on every 200ms UI tick.

---

## 2. SQLite Schema

```sql
CREATE TABLE tags (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  color_hex INTEGER NOT NULL,
  is_custom INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at_ms INTEGER NOT NULL
);

CREATE TABLE focus_sessions (
  id TEXT PRIMARY KEY,
  tag_id TEXT,
  session_type TEXT NOT NULL CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')),
  planned_duration_sec INTEGER NOT NULL,
  actual_duration_sec INTEGER NOT NULL,
  completed_at_ms INTEGER NOT NULL,
  local_day_key TEXT NOT NULL, -- 'YYYY-MM-DD' in device local timezone
  started_at_ms INTEGER,   -- first Start of the interval; NULL if skipped before starting
  cycle_start_ms INTEGER NOT NULL, -- cycle key: first start in the cycle
  round_number INTEGER NOT NULL,   -- 1..total_rounds
  total_rounds INTEGER NOT NULL,   -- rounds setting when recorded
  outcome TEXT NOT NULL CHECK (outcome IN ('completed', 'skipped', 'stopped')),
  FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE SET NULL
);

CREATE INDEX idx_sessions_day_key ON focus_sessions (local_day_key);
CREATE INDEX idx_sessions_completed_at ON focus_sessions (completed_at_ms);
CREATE INDEX idx_sessions_cycle_start ON focus_sessions (cycle_start_ms);

CREATE TABLE timer_snapshot (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  status TEXT NOT NULL CHECK (status IN ('idle', 'running', 'paused', 'completed')),
  session_type TEXT NOT NULL CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')),
  active_tag_id TEXT,
  current_round INTEGER NOT NULL DEFAULT 1,
  total_rounds INTEGER NOT NULL DEFAULT 4,
  planned_duration_ms INTEGER NOT NULL,
  remaining_ms_when_paused INTEGER NOT NULL,
  target_end_epoch_ms INTEGER, -- non-null ONLY when status == 'running'
  interval_start_ms INTEGER,   -- first Start of the current interval
  cycle_start_ms INTEGER       -- first start in the current cycle
);
```

### Schema version 3: fresh start
- `AppDatabase._version = 3`. Owner decision: the app is new, so any older database is dropped (`DROP TABLE` on every table) and `_create` builds the final schema and the seed tags. There is no migration code. The next schema change bumps the version and edits `_create` the same way, unless the owner decides otherwise.
- `completed_at_ms` means "ended at" for skipped and stopped rows.
- **Every total, streak, heatmap day and day panel uses `session_type = 'focus' AND actual_duration_sec > 0`** (`StatsRepository._focus`). Time run counts whether the interval finished, was stopped or was skipped. Breaks and intervals that never ran count nowhere.
- History is the one query without that filter. It lists every interval of the cycles that began in the last 30 days (`cycle_start_ms >= since`), so a cycle is never cut at the edge. It must never feed a total.
- A session whose tag was deleted before it was saved is saved without a tag (`TimerSnapshotRepository.save`). A snapshot that cannot be read loads as none and the app starts fresh.
- Android Auto Backup is off (`android:allowBackup="false"`).

### Default Seed Tags (`onCreate` Transaction)
1. `Deep Work` (`0xFFF4F4F5`)
2. `Coding` (`0xFF38BDF8`)
3. `Study` (`0xFFA78BFA`)
4. `Reading` (`0xFF34D399`)

---

## 3. Dart Domain Models
The models are in code, not here, so they cannot drift: `lib/features/timer/domain/timer_models.dart` (`SessionType`, `TimerStatus`, `SessionOutcome`, `WorkTag`, `FocusSessionRecord`, `TimerSettings`) and `lib/features/stats/domain/stats_models.dart` (read models).

---

## 4. Timer State Machine & Round Rules

### States & Monotonic Timing
- **`idle`**: Ready at full `plannedDurationMs`; `targetEndEpochMs == null`.
- **`running`**: Counting down to `targetEndEpochMs` (`nowEpochMs + remainingMs`). Remaining time is always `max(0, targetEndEpochMs! - nowEpochMs)`.
- **`paused`**: Frozen at `remainingMsWhenPaused`; `targetEndEpochMs == null`.
- **`completed`**: Interval finished (`remainingMs == 0`); `targetEndEpochMs == null`.
- **Wall clock, on purpose:** `targetEndEpochMs` and the alarms use epoch (wall-clock) time, not `elapsedRealtime`. Only epoch time survives a reboot or a killed app and can be saved in SQLite. Cost: a manual clock change shifts the timer, and the native progress chronometer disagrees until its next post. Time zone changes have no effect.

### Round Progression (`totalRounds = 4` default)
1. Finishing `focus` round `1` through `totalRounds - 1` -> `shortBreak` (`currentRound` stays unchanged).
2. Finishing `shortBreak` -> `focus` (`currentRound + 1`).
3. Finishing `focus` when `currentRound >= totalRounds` -> `longBreak`.
4. Finishing `longBreak` -> `focus` (`currentRound = 1`).

### Lifecycle & Skip Semantics
- **Recording:** Every interval that leaves its slot writes one `focus_sessions` row, built by one private `_record`. Time run = planned − remaining at that moment.
  - Finished: `completed` (the only outcome that counts).
  - Skip: `skipped`, always, even if the interval never started (0 s).
  - Reset, Start over, or a mode change while paused, on an interval that had started: `stopped`. Nothing is written if it never started.
  - Tag change on a paused focus that has time run, when the user confirms the switch: the time so far is saved as `completed` (planned = run) under the old tag, and the state becomes an idle full-length focus in the same round and cycle with the new tag. The tag cannot change while the timer runs.
- **Start stamps:** `_run` is the single place that starts an interval. It sets `intervalStartMs` and `cycleStartMs` only when empty, so a resume keeps them. `_prepareNextInterval` clears `intervalStartMs`, and `cycleStartMs` when the next round is 1. Reset interval and Start over also clear `cycleStartMs`, so each reset opens a new cycle. A skipped interval stamps the cycle first, so later rows share its key.
- **Auto-start catch-up:** The next interval starts when the previous one *ended*, not when the app noticed, so time while the phone is locked counts. `onTickOrAlarm` is called until the state stops changing (`TimerController._catchUp`), so every interval that ran out unseen is recorded at its true time.
- **Cycle end:** Auto-start never runs past the end of a cycle (`_shouldAutoStart`): when a long break ends, or is skipped, the next focus (round 1) waits for the user, with auto-start on or off, with the app open or closed. This also caps how many intervals can run unattended.
- **Actions from outside the app:** The widget and the notification send `pause`, `resume`, `start` or `tick` (`TimerController.handleAction`). An action that does not fit the state does nothing. With the app's engine alive the action goes to it; otherwise a headless engine runs `timerAction` (`lib/main.dart`) with `init(headless: true)`: no ticker, no wakelock, no haptics, no completion chime (the alarm rings itself), and the alarms of the running process are kept. A native end alarm (`TimerWidget.kt`) sends `tick` at the end of a running interval, so auto-start works with no screen. `start` returns false, and the app opens, until the notification permission prompt was shown once.
- **Alarms:** While an interval runs, an alarm (id 1) is set for its end, and with auto-start a second one (id 3; id 2 is the native progress notification) for the end of the interval that follows (`chainedInterval`). While the app is visible both are 3 s late (`TimerEffects.alarmGraceMs`) as a backstop: the ticker signals the end and then moves or cancels them, so they ring only if the app dies first. On hide they move to the exact end. An end that the hidden exact alarm already rang is not signalled again in the app. Stopping cancels pending alarms but leaves a shown completion.
- **Cold Start & Resume:** Load `timer_snapshot` and run `onTickOrAlarm(nowEpochMs, localNow, idGenerator: ...)` immediately so intervals completed while backgrounded or terminated are recorded and advanced accurately.

### State Machine Implementation
`lib/features/timer/domain/pomodoro_state_machine.dart` is the source of truth (`TimerState`, `PomodoroMachineResult`, `PomodoroStateMachine`). `TimerState` adds `intervalStartMs` and `cycleStartMs`. `reset`, `resetRounds`, `skip` and `selectSessionType` take `nowEpochMs`, `localNow` and `idGenerator` like `onTickOrAlarm`, because they can write a row (`sessionToPersist`).
