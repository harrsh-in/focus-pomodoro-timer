import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/stats/domain/cycles.dart';
import 'package:pomodoro/features/timer/domain/timer_models.dart';

const _min = 60 * 1000;

void main() {
  // Thursday 10 December 2026, 09:00 local.
  final base = DateTime(2026, 12, 10, 9);
  final t0 = base.millisecondsSinceEpoch;

  HistoryEntry entry(
    SessionType type,
    int round,
    int startMin,
    int endMin, {
    SessionOutcome outcome = SessionOutcome.completed,
    int? planned,
    int? run,
    int? total = 4,
    int? cycle = 0,
    DateTime? day,
  }) {
    final end = t0 + endMin * _min;
    return HistoryEntry(
      id: '$type$round$startMin',
      sessionType: type,
      outcome: outcome,
      tagName: null,
      tagColorHex: null,
      durationSec: (run ?? endMin - startMin) * 60,
      plannedSec: (planned ?? endMin - startMin) * 60,
      completedAtMs: end,
      localDayKey: _key(day ?? DateTime.fromMillisecondsSinceEpoch(end)),
      startedAtMs: t0 + startMin * _min,
      cycleStartMs: cycle == null ? null : t0 + cycle * _min,
      roundNumber: round,
      totalRounds: total,
    );
  }

  /// Four rounds, 25m focus, 5m breaks, a 15m long break; no gaps.
  List<HistoryEntry> fullCycle({int from = 0, int? long}) {
    HistoryEntry f(int r, int s) =>
        entry(SessionType.focus, r, from + s, from + s + 25, cycle: from);
    HistoryEntry b(int r, int s) =>
        entry(SessionType.shortBreak, r, from + s, from + s + 5, cycle: from);
    return [
      f(1, 0),
      b(1, 25),
      f(2, 30),
      b(2, 55),
      f(3, 60),
      b(3, 85),
      f(4, 90),
      entry(SessionType.longBreak, 4, from + 115, from + 130, cycle: from),
    ];
  }

  Cycle cycleOf(List<HistoryEntry> rows) => groupCycles(rows).single;

  group('cycles', () {
    test('a full cycle adds up and is complete', () {
      final c = cycleOf(fullCycle());
      expect(c.isComplete, isTrue);
      expect(c.completedRounds, {1, 2, 3, 4});
      expect(c.focusSec, 100 * 60);
      expect(c.breakSec, 30 * 60);
      expect(c.wallSec, 130 * 60);
      expect(c.plannedSec, 130 * 60);
      expect(c.pausedSec, 0);
      expect(c.waitingSec, 0);
      expect(c.settingsChanged, isFalse);
    });

    test('a cycle with rounds missing is partial', () {
      final c = cycleOf(fullCycle().take(4).toList());
      expect(c.isComplete, isFalse);
      expect(c.completedRounds, {1, 2});
    });

    test('a skipped long break still ends a cycle, a stopped one does not', () {
      List<HistoryEntry> withLong(SessionOutcome outcome) => [
        ...fullCycle().take(7),
        entry(
          SessionType.longBreak,
          4,
          115,
          117,
          cycle: 0,
          outcome: outcome,
          run: 2,
          planned: 15,
        ),
      ];
      expect(cycleOf(withLong(SessionOutcome.skipped)).isComplete, isTrue);
      expect(cycleOf(withLong(SessionOutcome.stopped)).isComplete, isFalse);
    });

    test('a skipped focus is not a finished round', () {
      final rows = fullCycle();
      rows[2] = entry(
        SessionType.focus,
        2,
        30,
        33,
        cycle: 0,
        outcome: SessionOutcome.skipped,
        planned: 25,
      );
      final c = cycleOf(rows);
      expect(c.isComplete, isFalse);
      expect(c.completedRounds, {1, 3, 4});
      // The 3 minutes it ran still count as focus time.
      expect(c.focusSec, (25 + 3 + 25 + 25) * 60);
    });

    test('pauses and gaps are worked out from the stored times', () {
      final c = cycleOf([
        // Ran 25m between 0 and 30: paused 5m.
        entry(SessionType.focus, 1, 0, 30, cycle: 0, run: 25, planned: 25),
        // 2 minutes pass before the break starts.
        entry(SessionType.shortBreak, 1, 32, 37, cycle: 0),
      ]);
      expect(c.pausedSec, 5 * 60);
      expect(c.waitingSec, 2 * 60);
      expect(c.wallSec, 37 * 60);
    });

    test('changed rounds or lengths mark the cycle', () {
      final rows = fullCycle();
      expect(cycleOf(rows).settingsChanged, isFalse);
      final lengths = [...rows]
        ..[2] = entry(SessionType.focus, 2, 30, 80, cycle: 0);
      expect(cycleOf(lengths).settingsChanged, isTrue);
      final rounds = [...rows]
        ..[7] = entry(SessionType.longBreak, 4, 115, 130, cycle: 0, total: 6);
      expect(cycleOf(rounds).settingsChanged, isTrue);
    });
  });

  group('history list', () {
    test('a cycle that crosses midnight is listed under its start day', () {
      final late = DateTime(2026, 12, 10, 23, 30);
      final start = late.millisecondsSinceEpoch;
      HistoryEntry row(int minutes, DateTime day, SessionType type) =>
          HistoryEntry(
            id: '$minutes',
            sessionType: type,
            outcome: SessionOutcome.completed,
            tagName: null,
            tagColorHex: null,
            durationSec: 25 * 60,
            plannedSec: 25 * 60,
            completedAtMs: start + minutes * _min,
            localDayKey: _key(day),
            startedAtMs: start + (minutes - 25) * _min,
            cycleStartMs: start,
            roundNumber: 1,
            totalRounds: 4,
          );
      final rows = [
        row(25, DateTime(2026, 12, 10), SessionType.focus),
        row(50, DateTime(2026, 12, 11), SessionType.focus),
      ];
      final days = groupHistory(groupCycles(rows), rows);
      expect(days.map((d) => d.day), [DateTime(2026, 12, 10)]);
      expect(days.single.items.single, isA<CycleItem>());
    });

    test('old rows without a cycle are plain focus rows under their day', () {
      final legacyFocus = entry(SessionType.focus, 1, 0, 25, cycle: null);
      final legacyBreak = entry(SessionType.shortBreak, 1, 25, 30, cycle: null);
      final recent = entry(
        SessionType.focus,
        1,
        24 * 60,
        24 * 60 + 25,
        cycle: 24 * 60,
      );
      final rows = [legacyFocus, legacyBreak, recent];
      final days = groupHistory(groupCycles(rows), rows);
      expect(days.map((d) => d.day), [
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 10),
      ]);
      expect(days.first.items.single, isA<CycleItem>());
      final plain = days.last.items.single as SessionItem;
      expect(plain.entry, same(legacyFocus));
    });
  });

  group('insights', () {
    List<String> insights(
      List<HistoryEntry> rows, {
      Map<String, DayFocus> days = const {},
    }) => buildInsights(
      cycles: groupCycles(rows),
      intervals: rows,
      dayTotals: days,
      now: DateTime(2026, 12, 10, 18),
    );

    /// [n] one-row cycles, one per day, each starting at [hour].
    List<HistoryEntry> focusRows(
      int n, {
      SessionOutcome outcome = SessionOutcome.completed,
      int hour = 9,
    }) => [
      for (var i = 0; i < n; i++)
        entry(
          SessionType.focus,
          1,
          i * 1440 + (hour - 9) * 60,
          i * 1440 + (hour - 9) * 60 + 25,
          cycle: i * 1440,
          outcome: outcome,
        ),
    ];

    test('nothing shows without data', () {
      expect(insights([]), isEmpty);
    });

    test('cycle length needs 3 complete cycles', () {
      final two = [...fullCycle(), ...fullCycle(from: 200)];
      expect(insights(two).where((l) => l.startsWith('Cycles take')), isEmpty);
      final three = [...two, ...fullCycle(from: 400)];
      expect(
        insights(three),
        contains('Cycles take 2h 10m on average (planned 2h 10m)'),
      );
    });

    test('finish rate needs 10 started focus rounds', () {
      List<HistoryEntry> rows(int n) => [
        ...focusRows(n - 2),
        ...focusRows(2, outcome: SessionOutcome.stopped).map(
          (e) => entry(
            SessionType.focus,
            1,
            5000 + e.completedAtMs ~/ _min,
            5025 + e.completedAtMs ~/ _min,
            cycle: 5000 + e.completedAtMs ~/ _min,
            outcome: SessionOutcome.stopped,
          ),
        ),
      ];
      expect(
        insights(rows(9)).where((l) => l.startsWith('You finished')),
        isEmpty,
      );
      expect(
        insights(rows(10)),
        contains('You finished 80% of the focus rounds you started'),
      );
    });

    test('busiest hours need 10 finished sessions', () {
      expect(
        insights(focusRows(9, hour: 10)).where((l) => l.startsWith('Most of')),
        isEmpty,
      );
      expect(
        insights(focusRows(10, hour: 10)),
        contains('Most of your focus happens 10 am–12 pm'),
      );
      expect(
        insights(focusRows(10)),
        contains('Most of your focus happens 9–11 am'),
      );
    });

    test('skipped breaks need 10 breaks and at least one skip', () {
      List<HistoryEntry> breaks(int n, int skipped) => [
        for (var i = 0; i < n; i++)
          entry(
            SessionType.shortBreak,
            1,
            i * 60,
            i * 60 + 5,
            cycle: i * 60,
            outcome: i < skipped
                ? SessionOutcome.skipped
                : SessionOutcome.completed,
          ),
      ];
      expect(insights(breaks(9, 4)).where((l) => l.contains('skip')), isEmpty);
      expect(insights(breaks(10, 0)).where((l) => l.contains('skip')), isEmpty);
      expect(insights(breaks(10, 4)), contains('You skip 40% of breaks'));
    });

    test('week against week needs a non-empty last week', () {
      // Now is Thursday 10 Dec: this week starts Mon 7, last week Mon 30 Nov.
      expect(insights([], days: {'2026-12-08': (sec: 3600, n: 1)}), isEmpty);
      expect(
        insights(
          [],
          days: {
            '2026-12-08': (sec: 6 * 3600 + 20 * 60, n: 5),
            '2026-12-02': (sec: 5 * 3600 + 10 * 60, n: 4),
          },
        ),
        ['This week 6h 20m vs last week 5h 10m (+23%)'],
      );
    });

    test('best weekday needs 14 days of history', () {
      // Tuesdays 17 and 24 Nov carry the focus, before the last two weeks.
      final days = {
        '2026-11-17': (sec: 7200, n: 3),
        '2026-11-24': (sec: 7200, n: 3),
        '2026-11-19': (sec: 1800, n: 1),
      };
      expect(insights([], days: days), ['Best weekday: Tue']);
      // Only 13 days since the first focus day.
      expect(insights([], days: {'2026-11-28': (sec: 7200, n: 3)}), isEmpty);
    });

    test('paused time needs 10 started focus rounds', () {
      List<HistoryEntry> rows(int n) => [
        for (var i = 0; i < n; i++)
          entry(
            SessionType.focus,
            1,
            i * 120,
            i * 120 + 29,
            cycle: i * 120,
            run: 25,
            planned: 25,
          ),
      ];
      expect(insights(rows(9)).where((l) => l.contains('paused')), isEmpty);
      expect(insights(rows(10)), contains('About 4m paused per focus session'));
    });

    test('a usual round count needs 60% of 3 or more cycles', () {
      List<HistoryEntry> cycles(List<int> rounds) => [
        for (var i = 0; i < rounds.length; i++)
          for (var r = 1; r <= rounds[i]; r++)
            entry(
              SessionType.focus,
              r,
              i * 500 + r * 30,
              i * 500 + r * 30 + 25,
              cycle: i * 500,
            ),
      ];
      expect(
        insights(cycles([3, 3, 2])),
        contains('You usually finish 3 rounds'),
      );
      expect(
        insights(cycles([3, 2, 1])).where((l) => l.contains('usually')),
        isEmpty,
      );
      expect(
        insights(cycles([3, 3])).where((l) => l.contains('usually')),
        isEmpty,
      );
    });

    test('at most three lines show', () {
      final rows = [
        ...fullCycle(),
        ...fullCycle(from: 200),
        ...fullCycle(from: 400),
      ];
      expect(
        insights(
          rows,
          days: {
            '2026-12-08': (sec: 7200, n: 4),
            '2026-12-02': (sec: 3600, n: 2),
          },
        ),
        hasLength(3),
      );
    });
  });
}

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
