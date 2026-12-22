# Database Schema & Timer State Machine

## 1. Local Persistence Architecture
- **100% Offline-First:** All data is stored locally on device using SQLite (`sqflite`) for relational entities (`tags`, `focus_sessions`, `timer_snapshot`) and a lightweight key-value store (`shared_preferences`) for user settings.
- **Foreign Keys:** Enable `PRAGMA foreign_keys = ON;` whenever opening the database connection.
- **Write Discipline:** Persist `timer_snapshot` only on state transitions (`startOrResume`, `pause`, `reset`, `skip`, `complete`, `selectSessionType`, `selectTag`), never on every 200ms UI tick.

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
  -- v2 columns (added with ALTER TABLE; NULL on rows saved before v2):
  started_at_ms INTEGER,   -- first Start of the interval; NULL if skipped before starting
  cycle_start_ms INTEGER,  -- cycle key: first start in the cycle
  round_number INTEGER,    -- 1..total_rounds
  total_rounds INTEGER,    -- rounds setting when recorded
  outcome TEXT NOT NULL DEFAULT 'completed', -- completed | skipped | stopped
  FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE SET NULL
);

CREATE INDEX idx_sessions_day_key ON focus_sessions (local_day_key);
CREATE INDEX idx_sessions_completed_at ON focus_sessions (completed_at_ms);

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
  interval_start_ms INTEGER,   -- v2: first Start of the current interval
  cycle_start_ms INTEGER       -- v2: first start in the current cycle
);
```

### Schema version 2
- `AppDatabase._version = 2`. `onCreate` builds the v1 tables, then runs `_onUpgrade(db, 1, 2)`, so new installs and upgrades end identical.
- The upgrade only runs `ALTER TABLE ... ADD COLUMN`. No backfill and no `CHECK` on `outcome` (the Dart enum enforces it).
- `completed_at_ms` means "ended at" for skipped and stopped rows.
- History is the one query that does not filter on `outcome`: it lists every interval of the last 30 days, grouped by `cycle_start_ms`. It must never feed a total.
- **Every total, streak, heatmap day and day panel uses `session_type = 'focus' AND outcome = 'completed'`** (`StatsRepository._focus`). Skipped and stopped rows are stored but never counted.
- Android Auto Backup is off (`android:allowBackup="false"`).

### Default Seed Tags (`onCreate` Transaction)
1. `Deep Work` (`0xFFF4F4F5`)
2. `Coding` (`0xFF38BDF8`)
3. `Study` (`0xFFA78BFA`)
4. `Reading` (`0xFF34D399`)

---

## 3. Dart Domain Models

```dart
enum SessionType { focus, shortBreak, longBreak }

enum TimerStatus { idle, running, paused, completed }

enum SessionOutcome { completed, skipped, stopped }

class WorkTag {
  final String id;
  final String name;
  final int colorHex;
  final bool isCustom;
  final int sortOrder;

  const WorkTag({
    required this.id,
    required this.name,
    required this.colorHex,
    this.isCustom = false,
    this.sortOrder = 0,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color_hex': colorHex,
        'is_custom': isCustom ? 1 : 0,
        'sort_order': sortOrder,
      };
}

class FocusSessionRecord {
  final String id;
  final String? tagId;
  final SessionType sessionType;
  final int plannedDurationSec;
  final int actualDurationSec;
  final int completedAtMs;
  final String localDayKey; // Format: YYYY-MM-DD in device local timezone
  final int? startedAtMs;
  final int? cycleStartMs;
  final int? roundNumber;
  final int? totalRounds;
  final SessionOutcome outcome; // completed | skipped | stopped

  const FocusSessionRecord({
    required this.id,
    required this.tagId,
    required this.sessionType,
    required this.plannedDurationSec,
    required this.actualDurationSec,
    required this.completedAtMs,
    required this.localDayKey,
    this.startedAtMs,
    this.cycleStartMs,
    this.roundNumber,
    this.totalRounds,
    this.outcome = SessionOutcome.completed,
  });

  static String formatDayKey(DateTime localTime) {
    final y = localTime.year.toString().padLeft(4, '0');
    final m = localTime.month.toString().padLeft(2, '0');
    final d = localTime.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'tag_id': tagId,
        'session_type': sessionType.name,
        'planned_duration_sec': plannedDurationSec,
        'actual_duration_sec': actualDurationSec,
        'completed_at_ms': completedAtMs,
        'local_day_key': localDayKey,
        'started_at_ms': startedAtMs,
        'cycle_start_ms': cycleStartMs,
        'round_number': roundNumber,
        'total_rounds': totalRounds,
        'outcome': outcome.name,
      };
}

class TimerSettings {
  final Duration focusDuration;
  final Duration shortBreakDuration;
  final Duration longBreakDuration;
  final int roundsBeforeLongBreak;
  final bool autoStartBreaks;
  final bool autoStartFocus;
  final bool keepScreenAwake;
  final bool hapticsEnabled;
  final String chimeId;

  const TimerSettings({
    this.focusDuration = const Duration(minutes: 25),
    this.shortBreakDuration = const Duration(minutes: 5),
    this.longBreakDuration = const Duration(minutes: 15),
    this.roundsBeforeLongBreak = 4,
    this.autoStartBreaks = false,
    this.autoStartFocus = false,
    this.keepScreenAwake = true,
    this.hapticsEnabled = true,
    this.chimeId = 'soft_bell',
  });

  Duration durationFor(SessionType type) {
    switch (type) {
      case SessionType.focus:
        return focusDuration;
      case SessionType.shortBreak:
        return shortBreakDuration;
      case SessionType.longBreak:
        return longBreakDuration;
    }
  }
}
```

---

## 4. Timer State Machine & Round Rules

### States & Monotonic Timing
- **`idle`**: Ready at full `plannedDurationMs`; `targetEndEpochMs == null`.
- **`running`**: Counting down to `targetEndEpochMs` (`nowEpochMs + remainingMs`). Remaining time is always `max(0, targetEndEpochMs! - nowEpochMs)`.
- **`paused`**: Frozen at `remainingMsWhenPaused`; `targetEndEpochMs == null`.
- **`completed`**: Interval finished (`remainingMs == 0`); `targetEndEpochMs == null`.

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
- **Start stamps:** `_run` is the single place that starts an interval. It sets `intervalStartMs` and `cycleStartMs` only when empty, so a resume keeps them. `_prepareNextInterval` clears `intervalStartMs`, and `cycleStartMs` when the next round is 1. Start over also clears `cycleStartMs`. A skipped interval stamps the cycle first, so later rows share its key.
- **Auto-start catch-up:** The next interval starts when the previous one *ended*, not when the app noticed, so time while the phone is locked counts. If that next interval has already run out unseen, it is not started: the state becomes `completed` and waits for the user. This stops hours of unattended intervals from being recorded.
- **Second alarm:** While the app is hidden and auto-start applies to the next interval, a second notification (id 3; id 2 is the native progress notification) is scheduled for the end of that interval (`chainedInterval`). Cancelled with the first.
- **Cold Start & Resume:** Load `timer_snapshot` and run `onTickOrAlarm(nowEpochMs, localNow, idGenerator: ...)` immediately so intervals completed while backgrounded or terminated are recorded and advanced accurately.

### State Machine Implementation
`lib/features/timer/domain/pomodoro_state_machine.dart` is the source of truth (`TimerState`, `PomodoroMachineResult`, `PomodoroStateMachine`). `TimerState` adds `intervalStartMs` and `cycleStartMs`. `reset`, `resetRounds`, `skip` and `selectSessionType` take `nowEpochMs`, `localNow` and `idGenerator` like `onTickOrAlarm`, because they can write a row (`sessionToPersist`).
