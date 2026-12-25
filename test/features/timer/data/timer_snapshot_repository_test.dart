import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/features/timer/data/timer_snapshot_repository.dart';
import 'package:pomodoro/features/timer/domain/pomodoro_state_machine.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/present.dart';
import '../../../helpers/test_database.dart';

FocusSessionRecord _record(String? tagId) => FocusSessionRecord(
  id: 's1',
  tagId: tagId,
  sessionType: SessionType.focus,
  plannedDurationSec: 1500,
  actualDurationSec: 1500,
  completedAtMs: 1765000000000,
  localDayKey: '2026-12-13',
  cycleStartMs: 1764000000000,
  roundNumber: 1,
  totalRounds: 4,
);

void main() {
  late Database database;
  late TimerSnapshotRepository repository;

  setUp(() async {
    database = await openTestDatabase();
    repository = TimerSnapshotRepository(database);
  });
  tearDown(() => database.close());

  const running = TimerState(
    status: TimerStatus.running,
    sessionType: SessionType.shortBreak,
    activeTagId: 'coding',
    currentRound: 3,
    totalRounds: 4,
    plannedDurationMs: 300000,
    remainingMsWhenPaused: 300000,
    targetEndEpochMs: 1765000000000,
  );

  test('returns null before anything is saved', () async {
    expect(await repository.load(), isNull);
  });

  test('round-trips a running snapshot', () async {
    await repository.save(running);
    final loaded = present(await repository.load());
    expect(loaded.status, TimerStatus.running);
    expect(loaded.sessionType, SessionType.shortBreak);
    expect(loaded.activeTagId, 'coding');
    expect(loaded.currentRound, 3);
    expect(loaded.totalRounds, 4);
    expect(loaded.plannedDurationMs, 300000);
    expect(loaded.remainingMsWhenPaused, 300000);
    expect(loaded.targetEndEpochMs, 1765000000000);
  });

  test(
    'round-trips the interval and cycle start, and null for old rows',
    () async {
      await repository.save(running);
      final old = present(await repository.load());
      expect(old.intervalStartMs, isNull);
      expect(old.cycleStartMs, isNull);

      await repository.save(
        running.copyWith(
          intervalStartMs: 1764999000000,
          cycleStartMs: 1764990000000,
        ),
      );
      final loaded = present(await repository.load());
      expect(loaded.intervalStartMs, 1764999000000);
      expect(loaded.cycleStartMs, 1764990000000);
    },
  );

  test('overwrites the single snapshot row', () async {
    await repository.save(running);
    await repository.save(
      running.copyWith(
        status: TimerStatus.paused,
        remainingMsWhenPaused: 1234,
        clearTargetEnd: true,
        clearTag: true,
      ),
    );
    final loaded = present(await repository.load());
    expect(loaded.status, TimerStatus.paused);
    expect(loaded.remainingMsWhenPaused, 1234);
    expect(loaded.targetEndEpochMs, isNull);
    expect(loaded.activeTagId, isNull);
    expect(await database.query('timer_snapshot'), hasLength(1));
  });

  test('records a completed session with the snapshot', () async {
    final record = _record('coding');
    await repository.save(running, completedSession: record);
    final sessions = await database.query('focus_sessions');
    expect(sessions.single, record.toMap());
  });

  test('a session whose tag was deleted is saved without a tag', () async {
    await repository.save(running, completedSession: _record('deleted-tag'));
    final sessions = await database.query('focus_sessions');
    expect(sessions.single['tag_id'], isNull);
    expect(sessions.single['id'], 's1');
  });

  test('a snapshot that cannot be read loads as none', () async {
    await repository.save(running);
    // The column has a CHECK, so switch it off to store an unknown type.
    await database.execute('PRAGMA ignore_check_constraints = ON');
    await database.update('timer_snapshot', {'session_type': 'nap'});
    expect(await repository.load(), isNull);
  });

  test('a failed session insert leaves the snapshot unchanged', () async {
    await repository.save(running, completedSession: _record(null));
    await expectLater(
      repository.save(
        running.copyWith(status: TimerStatus.completed, clearTargetEnd: true),
        // Same id as the saved one: the insert fails.
        completedSession: _record(null),
      ),
      throwsA(isA<DatabaseException>()),
    );
    expect((await repository.load())?.status, TimerStatus.running);
  });
}
