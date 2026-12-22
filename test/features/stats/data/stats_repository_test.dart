import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/test_database.dart';

void main() {
  late Database db;
  late StatsRepository repo;
  final now = DateTime(2026, 12, 13, 18);
  var counter = 0;

  Future<void> addSession(
    DateTime day, {
    int minutes = 25,
    int? run,
    String type = 'focus',
    String? tagId = 'coding',
    String outcome = 'completed',
  }) async {
    final completed = DateTime(day.year, day.month, day.day, 10, counter);
    await insertSession(db, {
      'id': 's${counter++}',
      'tag_id': tagId,
      'session_type': type,
      'planned_duration_sec': minutes * 60,
      'actual_duration_sec': (run ?? minutes) * 60,
      'completed_at_ms': completed.millisecondsSinceEpoch,
      'outcome': outcome,
      'local_day_key':
          '${day.year}-${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
    });
  }

  DateTime daysAgo(int n) => DateTime(now.year, now.month, now.day - n);

  setUp(() async {
    db = await openTestDatabase();
    repo = StatsRepository(db);
  });
  tearDown(() => db.close());

  test('empty database yields zeros', () async {
    final s = await repo.load(now);
    expect(s.todayFocusSec, 0);
    expect(s.todaySessions, 0);
    expect(s.streakDays, 0);
    expect(s.lastSevenDays, hasLength(7));
    expect(s.lastSevenDays.last.day, DateTime(2026, 12, 13));
    expect(s.tagBreakdown, isEmpty);
    expect(s.intervals, isEmpty);
  });

  test('today totals count focus sessions only', () async {
    await addSession(now);
    await addSession(now, minutes: 50);
    await addSession(now, minutes: 5, type: 'shortBreak', tagId: null);
    final s = await repo.load(now);
    expect(s.todayFocusSec, 75 * 60);
    expect(s.todaySessions, 2);
    // History keeps the break too; only the totals above skip it.
    expect(s.intervals, hasLength(3));
  });

  test('time run counts whatever the outcome; nothing else does', () async {
    await addSession(now);
    await addSession(now, minutes: 40, outcome: 'skipped');
    await addSession(now, minutes: 30, outcome: 'stopped');
    // A day where nothing ran is not a streak day.
    await addSession(daysAgo(1), run: 0, outcome: 'skipped');
    final s = await repo.load(now);
    expect(s.todayFocusSec, 95 * 60);
    expect(s.todaySessions, 3);
    expect(s.streakDays, 1);
    expect(s.lastSevenDays[5].focusSec, 0);
    expect(s.tagBreakdown.single.focusSec, 95 * 60);
    // History lists every interval, also the one that never ran.
    expect(s.intervals, hasLength(4));
  });

  test('day totals and detail cover one day of focus that ran', () async {
    await addSession(now);
    await addSession(now, minutes: 50, tagId: null);
    await addSession(now, minutes: 5, type: 'shortBreak', tagId: null);
    await addSession(now, outcome: 'skipped');
    await addSession(now, run: 0, outcome: 'skipped');
    await addSession(daysAgo(1));
    final s = await repo.load(now);
    expect(s.dayTotals, {
      '2026-12-13': (sec: 100 * 60, n: 3),
      '2026-12-12': (sec: 25 * 60, n: 1),
    });

    final detail = await repo.dayDetail('2026-12-13');
    expect(detail.map((e) => (e.durationSec, e.tagName)), [
      (25 * 60, 'Coding'),
      (50 * 60, null),
      (25 * 60, 'Coding'),
    ]);
    expect(await repo.dayDetail('2026-12-01'), isEmpty);
  });

  test('a renamed or deleted tag shows its new state in stats', () async {
    await addSession(now);
    final tags = TagRepository(db);
    await tags.update('coding', name: 'Code', colorHex: 0xFFF87171);
    expect((await repo.dayDetail('2026-12-13')).single.tagName, 'Code');

    await tags.delete('coding');
    final s = await repo.load(now);
    expect(s.intervals.single.tagName, isNull);
    // The time stays: it moves to "No tag".
    expect(s.tagBreakdown.single.name, 'No tag');
    expect(s.todayFocusSec, 25 * 60);
  });

  test('streak survives a today without focus but not a gap', () async {
    await addSession(daysAgo(1));
    await addSession(daysAgo(2));
    await addSession(daysAgo(4));
    expect((await repo.load(now)).streakDays, 2);

    await addSession(now);
    expect((await repo.load(now)).streakDays, 3);
  });

  test('seven-day chart and tag breakdown ignore older sessions', () async {
    await addSession(daysAgo(7), minutes: 90);
    await addSession(daysAgo(6), tagId: 'study');
    await addSession(now);
    await addSession(now, tagId: null);
    final s = await repo.load(now);
    expect(s.lastSevenDays.first.focusSec, 25 * 60);
    expect(s.lastSevenDays.last.focusSec, 50 * 60);
    // Equal totals, so order among them is unspecified.
    expect(
      s.tagBreakdown.map((t) => (t.name, t.focusSec)),
      unorderedEquals([
        ('Coding', 25 * 60),
        ('Study', 25 * 60),
        ('No tag', 25 * 60),
      ]),
    );
  });

  test('history lists whole cycles that began inside the window', () async {
    final since = DateTime(2026, 12, 13 - StatsRepository.historyDays + 1);
    final inside = since.millisecondsSinceEpoch;
    await insertSession(db, {
      'id': 'in-1',
      'completed_at_ms': inside + 1,
      'cycle_start_ms': inside,
    });
    await insertSession(db, {
      'id': 'in-2',
      'completed_at_ms': inside + 2,
      'cycle_start_ms': inside,
    });
    // Began a millisecond before the window: the whole cycle is left out.
    await insertSession(db, {
      'id': 'out',
      'completed_at_ms': inside + 3,
      'cycle_start_ms': inside - 1,
    });
    final s = await repo.load(now);
    expect(s.intervals.map((e) => e.id), ['in-2', 'in-1']);
  });

  test('intervals are newest first and can be deleted', () async {
    await addSession(daysAgo(1));
    await addSession(now);
    var s = await repo.load(now);
    expect(s.intervals.first.localDayKey, '2026-12-13');
    expect(s.intervals.first.tagName, 'Coding');

    await repo.deleteSession(s.intervals.first.id);
    s = await repo.load(now);
    expect(s.intervals.single.localDayKey, '2026-12-12');
  });
}
