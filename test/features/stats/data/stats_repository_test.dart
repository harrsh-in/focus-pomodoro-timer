import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/test_database.dart';

void main() {
  late Database database;
  late StatsRepository repository;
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
    await insertSession(database, {
      'id': 's${counter++}',
      'tag_id': tagId,
      'session_type': type,
      'planned_duration_sec': minutes * 60,
      'actual_duration_sec': (run ?? minutes) * 60,
      'completed_at_ms': completed.millisecondsSinceEpoch,
      'outcome': outcome,
      'local_day_key':
          '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
    });
  }

  DateTime daysAgo(int days) => DateTime(now.year, now.month, now.day - days);

  setUp(() async {
    database = await openTestDatabase();
    repository = StatsRepository(database);
  });
  tearDown(() => database.close());

  test('empty database yields zeros', () async {
    final summary = await repository.load(now);
    expect(summary.todayFocusSec, 0);
    expect(summary.todaySessions, 0);
    expect(summary.streakDays, 0);
    expect(summary.lastSevenDays, hasLength(7));
    expect(summary.lastSevenDays.last.day, DateTime(2026, 12, 13));
    expect(summary.tagBreakdown, isEmpty);
    expect(summary.intervals, isEmpty);
  });

  test('today totals count focus sessions only', () async {
    await addSession(now);
    await addSession(now, minutes: 50);
    await addSession(now, minutes: 5, type: 'shortBreak', tagId: null);
    final summary = await repository.load(now);
    expect(summary.todayFocusSec, 75 * 60);
    expect(summary.todaySessions, 2);
    // History keeps the break too; only the totals above skip it.
    expect(summary.intervals, hasLength(3));
  });

  test('time run counts whatever the outcome; nothing else does', () async {
    await addSession(now);
    await addSession(now, minutes: 40, outcome: 'skipped');
    await addSession(now, minutes: 30, outcome: 'stopped');
    // A day where nothing ran is not a streak day.
    await addSession(daysAgo(1), run: 0, outcome: 'skipped');
    final summary = await repository.load(now);
    expect(summary.todayFocusSec, 95 * 60);
    expect(summary.todaySessions, 3);
    expect(summary.streakDays, 1);
    expect(summary.lastSevenDays[5].focusSec, 0);
    expect(summary.tagBreakdown.single.focusSec, 95 * 60);
    // History lists every interval, also the one that never ran.
    expect(summary.intervals, hasLength(4));
  });

  test('day totals and detail cover one day of focus that ran', () async {
    await addSession(now);
    await addSession(now, minutes: 50, tagId: null);
    await addSession(now, minutes: 5, type: 'shortBreak', tagId: null);
    await addSession(now, outcome: 'skipped');
    await addSession(now, run: 0, outcome: 'skipped');
    await addSession(daysAgo(1));
    final summary = await repository.load(now);
    expect(summary.dayTotals, {
      '2026-12-13': (sec: 100 * 60, sessions: 3),
      '2026-12-12': (sec: 25 * 60, sessions: 1),
    });

    final detail = await repository.dayDetail('2026-12-13');
    expect(detail.map((entry) => (entry.durationSec, entry.tagName)), [
      (25 * 60, 'Coding'),
      (50 * 60, null),
      (25 * 60, 'Coding'),
    ]);
    expect(await repository.dayDetail('2026-12-01'), isEmpty);
  });

  test('a renamed or deleted tag shows its new state in stats', () async {
    await addSession(now);
    final tags = TagRepository(database);
    await tags.update('coding', name: 'Code', colorHex: 0xFFF87171);
    expect((await repository.dayDetail('2026-12-13')).single.tagName, 'Code');

    await tags.delete('coding');
    final summary = await repository.load(now);
    expect(summary.intervals.single.tagName, isNull);
    // The time stays: it moves to "No tag".
    expect(summary.tagBreakdown.single.name, 'No tag');
    expect(summary.todayFocusSec, 25 * 60);
  });

  test('streak survives a today without focus but not a gap', () async {
    await addSession(daysAgo(1));
    await addSession(daysAgo(2));
    await addSession(daysAgo(4));
    expect((await repository.load(now)).streakDays, 2);

    await addSession(now);
    expect((await repository.load(now)).streakDays, 3);
  });

  test('seven-day chart and tag breakdown ignore older sessions', () async {
    await addSession(daysAgo(7), minutes: 90);
    await addSession(daysAgo(6), tagId: 'study');
    await addSession(now);
    await addSession(now, tagId: null);
    final summary = await repository.load(now);
    expect(summary.lastSevenDays.first.focusSec, 25 * 60);
    expect(summary.lastSevenDays.last.focusSec, 50 * 60);
    // Equal totals, so order among them is unspecified.
    expect(
      summary.tagBreakdown.map((tag) => (tag.name, tag.focusSec)),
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
    await insertSession(database, {
      'id': 'in-1',
      'completed_at_ms': inside + 1,
      'cycle_start_ms': inside,
    });
    await insertSession(database, {
      'id': 'in-2',
      'completed_at_ms': inside + 2,
      'cycle_start_ms': inside,
    });
    // Began a millisecond before the window: the whole cycle is left out.
    await insertSession(database, {
      'id': 'out',
      'completed_at_ms': inside + 3,
      'cycle_start_ms': inside - 1,
    });
    final summary = await repository.load(now);
    expect(summary.intervals.map((entry) => entry.id), ['in-2', 'in-1']);
  });

  test('intervals are newest first and can be deleted', () async {
    await addSession(daysAgo(1));
    await addSession(now);
    var summary = await repository.load(now);
    expect(summary.intervals.first.localDayKey, '2026-12-13');
    expect(summary.intervals.first.tagName, 'Coding');

    await repository.deleteSession(summary.intervals.first.id);
    summary = await repository.load(now);
    expect(summary.intervals.single.localDayKey, '2026-12-12');
  });
}
