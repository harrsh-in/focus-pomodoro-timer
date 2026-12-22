import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/timer/data/timer_snapshot_repository.dart';
import 'package:pomodoro/features/timer/domain/pomodoro_state_machine.dart';
import 'package:pomodoro/features/timer/domain/timer_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
  late Database db;
  late TimerSnapshotRepository repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = TimerSnapshotRepository(db);
  });
  tearDown(() => db.close());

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
    expect(await repo.load(), isNull);
  });

  test('round-trips a running snapshot', () async {
    await repo.save(running);
    final loaded = (await repo.load())!;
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
      await repo.save(running);
      final old = (await repo.load())!;
      expect(old.intervalStartMs, isNull);
      expect(old.cycleStartMs, isNull);

      await repo.save(
        running.copyWith(
          intervalStartMs: 1764999000000,
          cycleStartMs: 1764990000000,
        ),
      );
      final loaded = (await repo.load())!;
      expect(loaded.intervalStartMs, 1764999000000);
      expect(loaded.cycleStartMs, 1764990000000);
    },
  );

  test('overwrites the single snapshot row', () async {
    await repo.save(running);
    await repo.save(
      running.copyWith(
        status: TimerStatus.paused,
        remainingMsWhenPaused: 1234,
        clearTargetEnd: true,
        clearTag: true,
      ),
    );
    final loaded = (await repo.load())!;
    expect(loaded.status, TimerStatus.paused);
    expect(loaded.remainingMsWhenPaused, 1234);
    expect(loaded.targetEndEpochMs, isNull);
    expect(loaded.activeTagId, isNull);
    expect(await db.query('timer_snapshot'), hasLength(1));
  });

  test('records a completed session with the snapshot', () async {
    final record = _record('coding');
    await repo.save(running, completedSession: record);
    final sessions = await db.query('focus_sessions');
    expect(sessions.single, record.toMap());
  });

  test('a session whose tag was deleted is saved without a tag', () async {
    await repo.save(running, completedSession: _record('deleted-tag'));
    final sessions = await db.query('focus_sessions');
    expect(sessions.single['tag_id'], isNull);
    expect(sessions.single['id'], 's1');
  });

  test('a snapshot that cannot be read loads as none', () async {
    await repo.save(running);
    // The column has a CHECK, so switch it off to store an unknown type.
    await db.execute('PRAGMA ignore_check_constraints = ON');
    await db.update('timer_snapshot', {'session_type': 'nap'});
    expect(await repo.load(), isNull);
  });

  test('a failed session insert leaves the snapshot unchanged', () async {
    await repo.save(running, completedSession: _record(null));
    await expectLater(
      repo.save(
        running.copyWith(status: TimerStatus.completed, clearTargetEnd: true),
        // Same id as the saved one: the insert fails.
        completedSession: _record(null),
      ),
      throwsA(isA<DatabaseException>()),
    );
    expect((await repo.load())!.status, TimerStatus.running);
  });
}
