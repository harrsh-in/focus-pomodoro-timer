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
      remainingMsWhenPaused:
          remainingMsWhenPaused ?? this.remainingMsWhenPaused,
      targetEndEpochMs: clearTargetEnd
          ? null
          : (targetEndEpochMs ?? this.targetEndEpochMs),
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

    // A completed state already holds the prepared next interval (see
    // onTickOrAlarm), so it starts at full duration exactly like idle.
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

  /// Starts the cycle over: an idle focus interval in round 1.
  PomodoroMachineResult resetRounds(TimerState state) {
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

    final completedAtMs = state.targetEndEpochMs!;
    // On cold start the interval may have ended long before now (even on a
    // previous day), so the day key comes from the completion instant.
    final completedLocal = localNow.subtract(
      Duration(milliseconds: nowEpochMs - completedAtMs),
    );
    final plannedSec = (state.plannedDurationMs / 1000).round();
    final record = FocusSessionRecord(
      id: idGenerator(),
      tagId: state.sessionType == SessionType.focus ? state.activeTagId : null,
      sessionType: state.sessionType,
      plannedDurationSec: plannedSec,
      actualDurationSec: plannedSec,
      completedAtMs: completedAtMs,
      localDayKey: FocusSessionRecord.formatDayKey(completedLocal),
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
      nextState: state.copyWith(activeTagId: tagId, clearTag: tagId == null),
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
