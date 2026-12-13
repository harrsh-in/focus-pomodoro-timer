import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/timer/domain/pomodoro_state_machine.dart';
import 'package:pomodoro/features/timer/domain/timer_models.dart';

const _min = 60 * 1000;
const _settings = TimerSettings();

void main() {
  final t0 = DateTime(2026, 12, 13, 9).millisecondsSinceEpoch;
  var idCounter = 0;
  String nextId() => 'session-${++idCounter}';

  TimerState initial([TimerSettings settings = _settings]) =>
      TimerState.initial(settings: settings, defaultTagId: 'deep-work');

  PomodoroMachineResult tick(
    PomodoroStateMachine machine,
    TimerState state,
    int nowMs,
  ) => machine.onTickOrAlarm(
    state,
    nowMs,
    DateTime.fromMillisecondsSinceEpoch(nowMs),
    idGenerator: nextId,
  );

  /// Starts the current interval and lets it run to its target end.
  PomodoroMachineResult runToCompletion(
    PomodoroStateMachine machine,
    TimerState state,
    int startMs,
  ) {
    final running = machine.startOrResume(state, startMs).nextState;
    return tick(machine, running, running.targetEndEpochMs!);
  }

  group('initial state', () {
    test('is an idle focus round 1 at full duration', () {
      final state = initial();
      expect(state.status, TimerStatus.idle);
      expect(state.sessionType, SessionType.focus);
      expect(state.currentRound, 1);
      expect(state.totalRounds, 4);
      expect(state.plannedDurationMs, 25 * _min);
      expect(state.targetEndEpochMs, isNull);
      expect(state.remainingMsAt(t0 + 999 * _min), 25 * _min);
      expect(state.progressAt(t0), 0);
    });
  });

  group('monotonic timing', () {
    const machine = PomodoroStateMachine(_settings);

    test('start sets target end from now and schedules an alarm', () {
      final result = machine.startOrResume(initial(), t0);
      expect(result.nextState.status, TimerStatus.running);
      expect(result.nextState.targetEndEpochMs, t0 + 25 * _min);
      expect(result.shouldScheduleAlarm, isTrue);
      expect(result.sessionToPersist, isNull);
    });

    test('remaining time derives only from target end and now', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      expect(running.remainingMsAt(t0), 25 * _min);
      expect(running.remainingMsAt(t0 + 1500), 25 * _min - 1500);
      // Querying out of order or skipping ahead never accumulates drift.
      expect(running.remainingMsAt(t0 + 20 * _min), 5 * _min);
      expect(running.remainingMsAt(t0 + 10 * _min), 15 * _min);
      expect(running.progressAt(t0 + 12 * _min + 30 * 1000), 0.5);
    });

    test('remaining time clamps to zero after the target end', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      expect(running.remainingMsAt(t0 + 26 * _min), 0);
      expect(running.progressAt(t0 + 26 * _min), 1.0);
    });

    test('start while running is a no-op', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final result = machine.startOrResume(running, t0 + 5 * _min);
      expect(result.nextState.targetEndEpochMs, t0 + 25 * _min);
      expect(result.shouldScheduleAlarm, isFalse);
    });

    test('tick before target end changes nothing', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final result = tick(machine, running, t0 + 25 * _min - 1);
      expect(identical(result.nextState, running), isTrue);
      expect(result.sessionToPersist, isNull);
    });

    test('tick at target end records the completed focus session', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final result = tick(machine, running, t0 + 25 * _min);
      final record = result.sessionToPersist!;
      expect(record.sessionType, SessionType.focus);
      expect(record.tagId, 'deep-work');
      expect(record.plannedDurationSec, 25 * 60);
      expect(record.actualDurationSec, 25 * 60);
      expect(record.completedAtMs, t0 + 25 * _min);
      expect(record.localDayKey, '2026-12-13');
      expect(result.nextState.lastCompletedSession, same(record));
      expect(result.shouldCancelAlarm, isTrue);
    });

    test('completed break sessions carry no tag', () {
      final afterFocus = runToCompletion(machine, initial(), t0).nextState;
      final result = runToCompletion(machine, afterFocus, t0 + 30 * _min);
      expect(result.sessionToPersist!.sessionType, SessionType.shortBreak);
      expect(result.sessionToPersist!.tagId, isNull);
    });
  });

  group('round progression', () {
    test('runs focus/short break rounds then a long break and wraps', () {
      const machine = PomodoroStateMachine(_settings);
      var state = initial();
      var now = t0;
      final seen = <(SessionType, int)>[];

      for (var i = 0; i < 9; i++) {
        seen.add((state.sessionType, state.currentRound));
        final result = runToCompletion(machine, state, now);
        now = result.sessionToPersist!.completedAtMs;
        state = result.nextState;
      }

      expect(seen, [
        (SessionType.focus, 1),
        (SessionType.shortBreak, 1),
        (SessionType.focus, 2),
        (SessionType.shortBreak, 2),
        (SessionType.focus, 3),
        (SessionType.shortBreak, 3),
        (SessionType.focus, 4),
        (SessionType.longBreak, 4),
        (SessionType.focus, 1),
      ]);
    });

    test('completion prepares the next interval without starting it', () {
      const machine = PomodoroStateMachine(_settings);
      final completed = runToCompletion(machine, initial(), t0).nextState;
      expect(completed.status, TimerStatus.completed);
      expect(completed.sessionType, SessionType.shortBreak);
      expect(completed.currentRound, 1);
      expect(completed.plannedDurationMs, 5 * _min);
      expect(completed.targetEndEpochMs, isNull);
      expect(completed.remainingMsAt(t0 + 99 * _min), 0);
    });

    test(
      'start after completion runs the prepared break, not the next focus',
      () {
        const machine = PomodoroStateMachine(_settings);
        final completed = runToCompletion(machine, initial(), t0).nextState;
        final now = t0 + 40 * _min;
        final result = machine.startOrResume(completed, now);
        expect(result.nextState.status, TimerStatus.running);
        expect(result.nextState.sessionType, SessionType.shortBreak);
        expect(result.nextState.currentRound, 1);
        expect(result.nextState.targetEndEpochMs, now + 5 * _min);
        expect(result.nextState.lastCompletedSession, isNull);
        expect(result.shouldScheduleAlarm, isTrue);
      },
    );

    test('honors a custom rounds-before-long-break count', () {
      const settings = TimerSettings(roundsBeforeLongBreak: 2);
      const machine = PomodoroStateMachine(settings);
      var state = initial(settings);
      state = runToCompletion(machine, state, t0).nextState; // focus 1
      state = runToCompletion(machine, state, t0).nextState; // short 1
      state = runToCompletion(machine, state, t0).nextState; // focus 2
      expect(state.sessionType, SessionType.longBreak);
      expect(state.plannedDurationMs, 15 * _min);
      expect(state.totalRounds, 2);
    });

    test('auto-start breaks starts the break at completion time', () {
      const machine = PomodoroStateMachine(
        TimerSettings(autoStartBreaks: true),
      );
      final end = t0 + 25 * _min;
      final result = runToCompletion(machine, initial(), t0);
      expect(result.nextState.status, TimerStatus.running);
      expect(result.nextState.sessionType, SessionType.shortBreak);
      expect(result.nextState.targetEndEpochMs, end + 5 * _min);
      expect(result.sessionToPersist, isNotNull);
      expect(result.shouldScheduleAlarm, isTrue);
      expect(result.shouldCancelAlarm, isFalse);
    });

    test('auto-start focus only applies to focus intervals', () {
      const machine = PomodoroStateMachine(TimerSettings(autoStartFocus: true));
      final afterFocus = runToCompletion(machine, initial(), t0).nextState;
      expect(afterFocus.status, TimerStatus.completed);

      final afterBreak = runToCompletion(
        machine,
        afterFocus,
        t0 + 30 * _min,
      ).nextState;
      expect(afterBreak.status, TimerStatus.running);
      expect(afterBreak.sessionType, SessionType.focus);
      expect(afterBreak.currentRound, 2);
    });
  });

  group('pause and resume', () {
    const machine = PomodoroStateMachine(_settings);

    test('pause freezes remaining time and cancels the alarm', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final result = machine.pause(running, t0 + 10 * _min);
      final paused = result.nextState;
      expect(paused.status, TimerStatus.paused);
      expect(paused.targetEndEpochMs, isNull);
      expect(paused.remainingMsWhenPaused, 15 * _min);
      expect(paused.remainingMsAt(t0 + 999 * _min), 15 * _min);
      expect(paused.progressAt(t0 + 999 * _min), closeTo(0.4, 1e-9));
      expect(result.shouldCancelAlarm, isTrue);
    });

    test('resume continues from the frozen remaining time', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final paused = machine.pause(running, t0 + 10 * _min).nextState;
      final resumeAt = t0 + 60 * _min;
      final result = machine.startOrResume(paused, resumeAt);
      final resumed = result.nextState;
      expect(resumed.status, TimerStatus.running);
      expect(resumed.targetEndEpochMs, resumeAt + 15 * _min);
      expect(resumed.plannedDurationMs, 25 * _min);
      expect(resumed.remainingMsAt(resumeAt), 15 * _min);
      expect(result.shouldScheduleAlarm, isTrue);
    });

    test('resume runs at least one second', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final paused = machine.pause(running, t0 + 25 * _min - 200).nextState;
      expect(paused.remainingMsWhenPaused, 200);
      final resumed = machine.startOrResume(paused, t0 + 30 * _min).nextState;
      expect(resumed.targetEndEpochMs, t0 + 30 * _min + 1000);
    });

    test('pause is a no-op unless running', () {
      final idle = initial();
      final result = machine.pause(idle, t0);
      expect(identical(result.nextState, idle), isTrue);
      expect(result.shouldCancelAlarm, isFalse);
    });

    test('ticks while paused never complete the interval', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final paused = machine.pause(running, t0 + 10 * _min).nextState;
      final result = tick(machine, paused, t0 + 999 * _min);
      expect(identical(result.nextState, paused), isTrue);
      expect(result.sessionToPersist, isNull);
    });
  });

  group('skip', () {
    const machine = PomodoroStateMachine(_settings);

    test(
      'skipping a running focus goes to an idle break without recording',
      () {
        final running = machine.startOrResume(initial(), t0).nextState;
        final result = machine.skip(running, t0 + 3 * _min);
        expect(result.sessionToPersist, isNull);
        expect(result.shouldCancelAlarm, isTrue);
        expect(result.shouldScheduleAlarm, isFalse);
        expect(result.nextState.status, TimerStatus.idle);
        expect(result.nextState.sessionType, SessionType.shortBreak);
        expect(result.nextState.currentRound, 1);
        expect(result.nextState.targetEndEpochMs, isNull);
        expect(result.nextState.remainingMsAt(t0), 5 * _min);
      },
    );

    test('skipping a short break advances the round', () {
      final onBreak = machine.skip(initial(), t0).nextState;
      final result = machine.skip(onBreak, t0);
      expect(result.nextState.sessionType, SessionType.focus);
      expect(result.nextState.currentRound, 2);
    });

    test('skipping a long break wraps to round 1', () {
      final longBreak = initial().copyWith(
        sessionType: SessionType.longBreak,
        currentRound: 4,
      );
      final result = machine.skip(longBreak, t0);
      expect(result.nextState.sessionType, SessionType.focus);
      expect(result.nextState.currentRound, 1);
    });

    test('skip with auto-start runs the next interval immediately', () {
      const auto = PomodoroStateMachine(TimerSettings(autoStartBreaks: true));
      final result = auto.skip(initial(), t0);
      expect(result.nextState.status, TimerStatus.running);
      expect(result.nextState.sessionType, SessionType.shortBreak);
      expect(result.nextState.targetEndEpochMs, t0 + 5 * _min);
      expect(result.shouldScheduleAlarm, isTrue);
      expect(result.sessionToPersist, isNull);
    });
  });

  group('reset', () {
    test('returns the current interval to idle at full duration', () {
      const machine = PomodoroStateMachine(_settings);
      final onBreak = machine.skip(initial(), t0).nextState;
      final running = machine.startOrResume(onBreak, t0).nextState;
      final result = machine.reset(running);
      expect(result.shouldCancelAlarm, isTrue);
      expect(result.nextState.status, TimerStatus.idle);
      expect(result.nextState.sessionType, SessionType.shortBreak);
      expect(result.nextState.currentRound, 1);
      expect(result.nextState.targetEndEpochMs, isNull);
      expect(result.nextState.remainingMsAt(t0 + 99 * _min), 5 * _min);
    });

    test('applies the latest settings durations and round count', () {
      const machine = PomodoroStateMachine(_settings);
      final running = machine.startOrResume(initial(), t0).nextState;
      final paused = machine.pause(running, t0 + _min).nextState;
      const updated = PomodoroStateMachine(
        TimerSettings(
          focusDuration: Duration(minutes: 50),
          roundsBeforeLongBreak: 6,
        ),
      );
      final reset = updated.reset(paused).nextState;
      expect(reset.plannedDurationMs, 50 * _min);
      expect(reset.remainingMsWhenPaused, 50 * _min);
      expect(reset.totalRounds, 6);
    });
  });

  group('resetRounds', () {
    test('returns to an idle focus interval in round 1', () {
      const machine = PomodoroStateMachine(_settings);
      var state = initial();
      for (var i = 0; i < 4; i++) {
        state = machine.skip(state, t0).nextState;
      }
      expect(state.currentRound, 3);
      expect(state.sessionType, SessionType.focus);

      final onBreak = machine.skip(state, t0).nextState;
      final running = machine.startOrResume(onBreak, t0).nextState;
      final result = machine.resetRounds(running);
      expect(result.shouldCancelAlarm, isTrue);
      expect(result.nextState.status, TimerStatus.idle);
      expect(result.nextState.sessionType, SessionType.focus);
      expect(result.nextState.currentRound, 1);
      expect(result.nextState.activeTagId, 'deep-work');
      expect(result.nextState.targetEndEpochMs, isNull);
      expect(result.nextState.remainingMsAt(t0 + 99 * _min), 25 * _min);
    });
  });

  group('selection', () {
    const machine = PomodoroStateMachine(_settings);

    test('selecting a session type loads its full duration', () {
      final result = machine.selectSessionType(
        initial(),
        SessionType.longBreak,
      );
      expect(result.nextState.status, TimerStatus.idle);
      expect(result.nextState.sessionType, SessionType.longBreak);
      expect(result.nextState.plannedDurationMs, 15 * _min);
    });

    test('selecting a session type is ignored while running', () {
      final running = machine.startOrResume(initial(), t0).nextState;
      final result = machine.selectSessionType(running, SessionType.longBreak);
      expect(identical(result.nextState, running), isTrue);
    });

    test('selecting a tag sets and clears the active tag', () {
      final coding = machine.selectTag(initial(), 'coding').nextState;
      expect(coding.activeTagId, 'coding');
      expect(machine.selectTag(coding, null).nextState.activeTagId, isNull);
    });
  });

  group('restore from snapshot', () {
    const machine = PomodoroStateMachine(_settings);

    TimerState runningSnapshot({required int targetEnd}) => TimerState(
      status: TimerStatus.running,
      sessionType: SessionType.focus,
      activeTagId: 'coding',
      currentRound: 2,
      totalRounds: 4,
      plannedDurationMs: 25 * _min,
      remainingMsWhenPaused: 25 * _min,
      targetEndEpochMs: targetEnd,
    );

    test('a still-running snapshot resumes counting toward its target end', () {
      final snapshot = runningSnapshot(targetEnd: t0 + 10 * _min);
      final result = tick(machine, snapshot, t0);
      expect(identical(result.nextState, snapshot), isTrue);
      expect(result.nextState.remainingMsAt(t0), 10 * _min);
    });

    test(
      'an interval that ended while terminated is recorded and advanced',
      () {
        final end = DateTime(2026, 12, 13, 23, 50).millisecondsSinceEpoch;
        final localNow = DateTime(2026, 12, 14, 8);
        final result = machine.onTickOrAlarm(
          runningSnapshot(targetEnd: end),
          localNow.millisecondsSinceEpoch,
          localNow,
          idGenerator: () => 'restored',
        );

        final record = result.sessionToPersist!;
        expect(record.id, 'restored');
        expect(record.tagId, 'coding');
        expect(record.completedAtMs, end);
        expect(record.localDayKey, '2026-12-13');
        expect(result.nextState.status, TimerStatus.completed);
        expect(result.nextState.sessionType, SessionType.shortBreak);
        expect(result.nextState.currentRound, 2);
      },
    );

    test('a paused snapshot keeps its frozen remaining time', () {
      final snapshot = runningSnapshot(targetEnd: t0).copyWith(
        status: TimerStatus.paused,
        remainingMsWhenPaused: 7 * _min,
        clearTargetEnd: true,
      );
      final result = tick(machine, snapshot, t0 + 999 * _min);
      expect(identical(result.nextState, snapshot), isTrue);
      expect(snapshot.remainingMsAt(t0 + 999 * _min), 7 * _min);
    });
  });
}
