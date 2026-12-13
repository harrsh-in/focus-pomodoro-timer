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
  target_end_epoch_ms INTEGER -- non-null ONLY when status == 'running'
);
```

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

  const FocusSessionRecord({
    required this.id,
    required this.tagId,
    required this.sessionType,
    required this.plannedDurationSec,
    required this.actualDurationSec,
    required this.completedAtMs,
    required this.localDayKey,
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
- **Skip:** Cancels any active alarm, does **not** record a completed session in `focus_sessions`, and advances to the prepared next interval.
- **Cold Start & Resume:** Load `timer_snapshot` and run `onTickOrAlarm(nowEpochMs, localNow, idGenerator: ...)` immediately so intervals completed while backgrounded or terminated are recorded and advanced accurately.

### Dart State Machine Implementation

```dart
import 'dart:math' as math;

class TimerState {
  final TimerStatus status;
  final SessionType sessionType;
  final String? activeTagId;
  final int currentRound;
  final int totalRounds;
  final int plannedDurationMs;
  final int remainingMsWhenPaused;
  final int? targetEndEpochMs;
  final FocusSessionRecord? lastCompletedSession;

  const TimerState({
    required this.status,
    required this.sessionType,
    required this.activeTagId,
    required this.currentRound,
    required this.totalRounds,
    required this.plannedDurationMs,
    required this.remainingMsWhenPaused,
    required this.targetEndEpochMs,
    this.lastCompletedSession,
  });

  factory TimerState.initial({
    required TimerSettings settings,
    String? defaultTagId,
  }) {
    final plannedMs = settings.focusDuration.inMilliseconds;
    return TimerState(
      status: TimerStatus.idle,
      sessionType: SessionType.focus,
      activeTagId: defaultTagId,
      currentRound: 1,
      totalRounds: settings.roundsBeforeLongBreak,
      plannedDurationMs: plannedMs,
      remainingMsWhenPaused: plannedMs,
      targetEndEpochMs: null,
    );
  }

  int remainingMsAt(int nowEpochMs) {
    switch (status) {
      case TimerStatus.idle:
        return plannedDurationMs;
      case TimerStatus.paused:
        return remainingMsWhenPaused;
      case TimerStatus.completed:
        return 0;
      case TimerStatus.running:
        final end = targetEndEpochMs;
        if (end == null) return 0;
        return math.max(0, end - nowEpochMs);
    }
  }

  double progressAt(int nowEpochMs) {
    if (plannedDurationMs <= 0) return 0;
    final rem = remainingMsAt(nowEpochMs);
    return ((plannedDurationMs - rem) / plannedDurationMs).clamp(0.0, 1.0);
  }

  TimerState copyWith({
    TimerStatus? status,
    SessionType? sessionType,
    String? activeTagId,
    bool clearTag = false,
    int? currentRound,
    int? totalRounds,
    int? plannedDurationMs,
    int? remainingMsWhenPaused,
    int? targetEndEpochMs,
    bool clearTargetEnd = false,
    FocusSessionRecord? lastCompletedSession,
    bool clearLastCompleted = false,
  }) {
    return TimerState(
      status: status ?? this.status,
      sessionType: sessionType ?? this.sessionType,
      activeTagId: clearTag ? null : (activeTagId ?? this.activeTagId),
      currentRound: currentRound ?? this.currentRound,
      totalRounds: totalRounds ?? this.totalRounds,
      plannedDurationMs: plannedDurationMs ?? this.plannedDurationMs,
      remainingMsWhenPaused: remainingMsWhenPaused ?? this.remainingMsWhenPaused,
      targetEndEpochMs:
          clearTargetEnd ? null : (targetEndEpochMs ?? this.targetEndEpochMs),
      lastCompletedSession: clearLastCompleted
          ? null
          : (lastCompletedSession ?? this.lastCompletedSession),
    );
  }
}

class PomodoroMachineResult {
  final TimerState nextState;
  final FocusSessionRecord? sessionToPersist;
  final bool shouldScheduleAlarm;
  final bool shouldCancelAlarm;

  const PomodoroMachineResult({
    required this.nextState,
    this.sessionToPersist,
    this.shouldScheduleAlarm = false,
    this.shouldCancelAlarm = false,
  });
}

class PomodoroStateMachine {
  final TimerSettings settings;

  const PomodoroStateMachine(this.settings);

  PomodoroMachineResult startOrResume(TimerState state, int nowEpochMs) {
    if (state.status == TimerStatus.running) {
      return PomodoroMachineResult(nextState: state);
    }

    if (state.status == TimerStatus.completed) {
      final prepared = _prepareNextInterval(state);
      final durationMs = prepared.plannedDurationMs;
      return PomodoroMachineResult(
        nextState: prepared.copyWith(
          status: TimerStatus.running,
          remainingMsWhenPaused: durationMs,
          targetEndEpochMs: nowEpochMs + durationMs,
          clearLastCompleted: true,
        ),
        shouldScheduleAlarm: true,
      );
    }

    final durationToRun = state.status == TimerStatus.paused
        ? math.max(1000, state.remainingMsWhenPaused)
        : state.plannedDurationMs;

    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.running,
        remainingMsWhenPaused: durationToRun,
        targetEndEpochMs: nowEpochMs + durationToRun,
        clearLastCompleted: true,
      ),
      shouldScheduleAlarm: true,
    );
  }

  PomodoroMachineResult pause(TimerState state, int nowEpochMs) {
    if (state.status != TimerStatus.running || state.targetEndEpochMs == null) {
      return PomodoroMachineResult(nextState: state);
    }
    final rem = math.max(0, state.targetEndEpochMs! - nowEpochMs);
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.paused,
        remainingMsWhenPaused: rem,
        clearTargetEnd: true,
      ),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult reset(TimerState state) {
    final fullMs = settings.durationFor(state.sessionType).inMilliseconds;
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.idle,
        totalRounds: settings.roundsBeforeLongBreak,
        plannedDurationMs: fullMs,
        remainingMsWhenPaused: fullMs,
        clearTargetEnd: true,
        clearLastCompleted: true,
      ),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult skip(TimerState state, int nowEpochMs) {
    final next = _prepareNextInterval(state);
    final shouldAutoStart = _shouldAutoStart(next.sessionType);

    if (shouldAutoStart) {
      return PomodoroMachineResult(
        nextState: next.copyWith(
          status: TimerStatus.running,
          remainingMsWhenPaused: next.plannedDurationMs,
          targetEndEpochMs: nowEpochMs + next.plannedDurationMs,
        ),
        shouldScheduleAlarm: true,
      );
    }

    return PomodoroMachineResult(
      nextState: next.copyWith(
        status: TimerStatus.idle,
        remainingMsWhenPaused: next.plannedDurationMs,
        clearTargetEnd: true,
      ),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult onTickOrAlarm(
    TimerState state,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
    if (state.status != TimerStatus.running || state.targetEndEpochMs == null) {
      return PomodoroMachineResult(nextState: state);
    }

    if (nowEpochMs < state.targetEndEpochMs!) {
      return PomodoroMachineResult(nextState: state);
    }

    final plannedSec = (state.plannedDurationMs / 1000).round();
    final record = FocusSessionRecord(
      id: idGenerator(),
      tagId: state.sessionType == SessionType.focus ? state.activeTagId : null,
      sessionType: state.sessionType,
      plannedDurationSec: plannedSec,
      actualDurationSec: plannedSec,
      completedAtMs: state.targetEndEpochMs!,
      localDayKey: FocusSessionRecord.formatDayKey(localNow),
    );

    final next = _prepareNextInterval(
      state.copyWith(lastCompletedSession: record),
    );
    final shouldAutoStart = _shouldAutoStart(next.sessionType);

    if (shouldAutoStart) {
      return PomodoroMachineResult(
        nextState: next.copyWith(
          status: TimerStatus.running,
          remainingMsWhenPaused: next.plannedDurationMs,
          targetEndEpochMs: nowEpochMs + next.plannedDurationMs,
        ),
        sessionToPersist: record,
        shouldScheduleAlarm: true,
      );
    }

    return PomodoroMachineResult(
      nextState: next.copyWith(
        status: TimerStatus.completed,
        remainingMsWhenPaused: next.plannedDurationMs,
        clearTargetEnd: true,
      ),
      sessionToPersist: record,
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult selectSessionType(TimerState state, SessionType type) {
    if (state.status == TimerStatus.running) {
      return PomodoroMachineResult(nextState: state);
    }
    final fullMs = settings.durationFor(type).inMilliseconds;
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.idle,
        sessionType: type,
        plannedDurationMs: fullMs,
        remainingMsWhenPaused: fullMs,
        clearTargetEnd: true,
        clearLastCompleted: true,
      ),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult selectTag(TimerState state, String? tagId) {
    return PomodoroMachineResult(
      nextState: state.copyWith(
        activeTagId: tagId,
        clearTag: tagId == null,
      ),
    );
  }

  bool _shouldAutoStart(SessionType nextType) {
    if (nextType == SessionType.focus) {
      return settings.autoStartFocus;
    }
    return settings.autoStartBreaks;
  }

  TimerState _prepareNextInterval(TimerState current) {
    final rounds = settings.roundsBeforeLongBreak;

    if (current.sessionType == SessionType.focus) {
      final isLongBreakDue = current.currentRound >= rounds;
      final nextType =
          isLongBreakDue ? SessionType.longBreak : SessionType.shortBreak;
      final nextMs = settings.durationFor(nextType).inMilliseconds;
      return current.copyWith(
        sessionType: nextType,
        currentRound: current.currentRound.clamp(1, rounds),
        totalRounds: rounds,
        plannedDurationMs: nextMs,
        remainingMsWhenPaused: nextMs,
        clearTargetEnd: true,
      );
    }

    final nextRound =
        current.sessionType == SessionType.longBreak ||
                current.currentRound >= rounds
            ? 1
            : current.currentRound + 1;
    final nextMs = settings.durationFor(SessionType.focus).inMilliseconds;

    return current.copyWith(
      sessionType: SessionType.focus,
      currentRound: nextRound,
      totalRounds: rounds,
      plannedDurationMs: nextMs,
      remainingMsWhenPaused: nextMs,
      clearTargetEnd: true,
    );
  }
}
```