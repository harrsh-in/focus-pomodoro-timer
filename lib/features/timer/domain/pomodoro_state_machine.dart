import 'dart:math' as math;

import 'timer_models.dart';

class TimerState {
  final TimerStatus status;
  final SessionType sessionType;
  final String? activeTagId;
  final int currentRound;
  final int totalRounds;
  final int plannedDurationMs;
  final int remainingMsWhenPaused;
  final int? targetEndEpochMs;

  /// First Start of the current interval; null until it starts.
  final int? intervalStartMs;

  /// Start of the first interval of the current cycle; null until it starts.
  final int? cycleStartMs;

  const TimerState({
    required this.status,
    required this.sessionType,
    required this.activeTagId,
    required this.currentRound,
    required this.totalRounds,
    required this.plannedDurationMs,
    required this.remainingMsWhenPaused,
    required this.targetEndEpochMs,
    this.intervalStartMs,
    this.cycleStartMs,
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
    int? intervalStartMs,
    bool clearIntervalStart = false,
    int? cycleStartMs,
    bool clearCycleStart = false,
  }) {
    return TimerState(
      status: status ?? this.status,
      sessionType: sessionType ?? this.sessionType,
      activeTagId: clearTag ? null : (activeTagId ?? this.activeTagId),
      currentRound: currentRound ?? this.currentRound,
      totalRounds: totalRounds ?? this.totalRounds,
      plannedDurationMs: plannedDurationMs ?? this.plannedDurationMs,
      remainingMsWhenPaused:
          remainingMsWhenPaused ?? this.remainingMsWhenPaused,
      targetEndEpochMs: clearTargetEnd
          ? null
          : (targetEndEpochMs ?? this.targetEndEpochMs),
      intervalStartMs: clearIntervalStart
          ? null
          : (intervalStartMs ?? this.intervalStartMs),
      cycleStartMs: clearCycleStart
          ? null
          : (cycleStartMs ?? this.cycleStartMs),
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

    // A completed state already holds the prepared next interval (see
    // onTickOrAlarm), so it starts at full duration exactly like idle.
    final durationToRun = state.status == TimerStatus.paused
        ? math.max(1000, state.remainingMsWhenPaused)
        : state.plannedDurationMs;

    return PomodoroMachineResult(
      nextState: _run(state, nowEpochMs, durationToRun),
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

  PomodoroMachineResult reset(
    TimerState state,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
    final fullMs = settings.durationFor(state.sessionType).inMilliseconds;
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.idle,
        totalRounds: settings.roundsBeforeLongBreak,
        plannedDurationMs: fullMs,
        remainingMsWhenPaused: fullMs,
        clearTargetEnd: true,
        clearIntervalStart: true,
      ),
      sessionToPersist: _stopped(state, nowEpochMs, localNow, idGenerator),
      shouldCancelAlarm: true,
    );
  }

  /// Starts the cycle over: an idle focus interval in round 1.
  PomodoroMachineResult resetRounds(
    TimerState state,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
    final fullMs = settings.focusDuration.inMilliseconds;
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.idle,
        sessionType: SessionType.focus,
        currentRound: 1,
        totalRounds: settings.roundsBeforeLongBreak,
        plannedDurationMs: fullMs,
        remainingMsWhenPaused: fullMs,
        clearTargetEnd: true,
        clearIntervalStart: true,
        clearCycleStart: true,
      ),
      sessionToPersist: _stopped(state, nowEpochMs, localNow, idGenerator),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult skip(
    TimerState state,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
    // A skipped interval is recorded even if it never started, so the cycle
    // shows it. Stamping the cycle first keeps later rows in the same one.
    final cycleStartMs = state.cycleStartMs ?? nowEpochMs;
    final record = _record(
      state.copyWith(cycleStartMs: cycleStartMs),
      nowEpochMs,
      SessionOutcome.skipped,
      localNow,
      idGenerator,
    );
    final next = _prepareNextInterval(
      state.copyWith(cycleStartMs: cycleStartMs),
    );

    if (_shouldAutoStart(next.sessionType)) {
      return PomodoroMachineResult(
        nextState: _run(next, nowEpochMs, next.plannedDurationMs),
        sessionToPersist: record,
        shouldScheduleAlarm: true,
      );
    }

    return PomodoroMachineResult(
      nextState: next.copyWith(
        status: TimerStatus.idle,
        remainingMsWhenPaused: next.plannedDurationMs,
        clearTargetEnd: true,
      ),
      sessionToPersist: record,
      shouldCancelAlarm: true,
    );
  }

  /// With [catchUp] the auto-started next interval starts even if it has run
  /// out (the second alarm told the user it ended); the following call,
  /// without [catchUp], records it, and an interval after it that has run out
  /// waits.
  PomodoroMachineResult onTickOrAlarm(
    TimerState state,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
    bool catchUp = false,
  }) {
    if (state.status != TimerStatus.running || state.targetEndEpochMs == null) {
      return PomodoroMachineResult(nextState: state);
    }

    if (nowEpochMs < state.targetEndEpochMs!) {
      return PomodoroMachineResult(nextState: state);
    }

    final completedAtMs = state.targetEndEpochMs!;
    // On cold start the interval may have ended long before now (even on a
    // previous day), so the day key comes from the completion instant.
    final completedLocal = localNow.subtract(
      Duration(milliseconds: nowEpochMs - completedAtMs),
    );
    final record = _record(
      state,
      completedAtMs,
      SessionOutcome.completed,
      completedLocal,
      idGenerator,
    );

    final next = _prepareNextInterval(state);

    // Auto-start begins when the previous interval ended, not now, so the
    // time while the phone was locked still counts. An interval that has
    // already run out unseen is not started: no one was there, so the app
    // waits instead of recording hours of unattended intervals.
    if (_shouldAutoStart(next.sessionType) &&
        (catchUp || completedAtMs + next.plannedDurationMs > nowEpochMs)) {
      return PomodoroMachineResult(
        nextState: _run(next, completedAtMs, next.plannedDurationMs),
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

  PomodoroMachineResult selectSessionType(
    TimerState state,
    SessionType type,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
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
        clearIntervalStart: true,
      ),
      sessionToPersist: _stopped(state, nowEpochMs, localNow, idGenerator),
      shouldCancelAlarm: true,
    );
  }

  PomodoroMachineResult selectTag(TimerState state, String? tagId) {
    return PomodoroMachineResult(
      nextState: state.copyWith(activeTagId: tagId, clearTag: tagId == null),
    );
  }

  /// Retags a focus interval that was started and is now paused. The time run
  /// so far is saved as a finished session with the old tag, and a fresh
  /// full-length focus interval in the same round waits, ready to start, with
  /// [tagId].
  PomodoroMachineResult splitForTag(
    TimerState state,
    String? tagId,
    int nowEpochMs,
    DateTime localNow, {
    required String Function() idGenerator,
  }) {
    final fullMs = settings.focusDuration.inMilliseconds;
    return PomodoroMachineResult(
      nextState: state.copyWith(
        status: TimerStatus.idle,
        activeTagId: tagId,
        clearTag: tagId == null,
        plannedDurationMs: fullMs,
        remainingMsWhenPaused: fullMs,
        clearTargetEnd: true,
        clearIntervalStart: true,
      ),
      sessionToPersist: _record(
        state,
        nowEpochMs,
        SessionOutcome.completed,
        localNow,
        idGenerator,
        plannedIsRun: true,
      ),
      shouldCancelAlarm: true,
    );
  }

  /// The interval that auto-start runs right after the running one, with
  /// its end time; null when the next interval waits for the user. Lets the
  /// app schedule a second alarm while it is hidden.
  ({int endEpochMs, TimerState next})? chainedInterval(TimerState state) {
    final end = state.targetEndEpochMs;
    if (state.status != TimerStatus.running || end == null) return null;
    final next = _prepareNextInterval(state);
    if (!_shouldAutoStart(next.sessionType)) return null;
    return (endEpochMs: end + next.plannedDurationMs, next: next);
  }

  /// Runs [state] for [durationMs] from [startMs]. The first run of an
  /// interval or cycle stamps its start; a resume keeps it.
  TimerState _run(TimerState state, int startMs, int durationMs) =>
      state.copyWith(
        status: TimerStatus.running,
        remainingMsWhenPaused: durationMs,
        targetEndEpochMs: startMs + durationMs,
        intervalStartMs: state.intervalStartMs ?? startMs,
        cycleStartMs: state.cycleStartMs ?? startMs,
      );

  /// Row for an interval that ended at [atMs]. Time run is the planned time
  /// minus what was left; an interval that never started ran 0.
  FocusSessionRecord _record(
    TimerState state,
    int atMs,
    SessionOutcome outcome,
    DateTime localNow,
    String Function() idGenerator, {
    bool plannedIsRun = false,
  }) {
    final started =
        state.status == TimerStatus.running ||
        state.status == TimerStatus.paused;
    final ranMs = started
        ? math.min(
            state.plannedDurationMs,
            math.max(0, state.plannedDurationMs - state.remainingMsAt(atMs)),
          )
        : 0;
    return FocusSessionRecord(
      id: idGenerator(),
      tagId: state.sessionType == SessionType.focus ? state.activeTagId : null,
      sessionType: state.sessionType,
      plannedDurationSec:
          ((plannedIsRun ? ranMs : state.plannedDurationMs) / 1000).round(),
      actualDurationSec: (ranMs / 1000).round(),
      completedAtMs: atMs,
      localDayKey: FocusSessionRecord.formatDayKey(localNow),
      startedAtMs: state.intervalStartMs,
      cycleStartMs: state.cycleStartMs ?? atMs,
      roundNumber: state.currentRound,
      totalRounds: state.totalRounds,
      outcome: outcome,
    );
  }

  /// Row for a started interval that is thrown away; null if not started.
  FocusSessionRecord? _stopped(
    TimerState state,
    int nowEpochMs,
    DateTime localNow,
    String Function() idGenerator,
  ) => state.intervalStartMs == null
      ? null
      : _record(
          state,
          nowEpochMs,
          SessionOutcome.stopped,
          localNow,
          idGenerator,
        );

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
      final nextType = isLongBreakDue
          ? SessionType.longBreak
          : SessionType.shortBreak;
      final nextMs = settings.durationFor(nextType).inMilliseconds;
      return current.copyWith(
        sessionType: nextType,
        currentRound: current.currentRound.clamp(1, rounds),
        totalRounds: rounds,
        plannedDurationMs: nextMs,
        remainingMsWhenPaused: nextMs,
        clearTargetEnd: true,
        clearIntervalStart: true,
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
      clearIntervalStart: true,
      // Round 1 opens a new cycle.
      clearCycleStart: nextRound == 1,
    );
  }
}
