import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/features/stats/domain/cycle.dart';
import 'package:pomodoro/features/stats/domain/history_grouping.dart';
import 'package:pomodoro/features/stats/domain/insights.dart';
import 'package:pomodoro/features/stats/domain/stats_models.dart';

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
    int total = 4,
    int cycle = 0,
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
      cycleStartMs: t0 + cycle * _min,
      roundNumber: round,
      totalRounds: total,
    );
  }

  // Four rounds, 25m focus, 5m breaks, a 15m long break; no gaps.
  List<HistoryEntry> fullCycle({int from = 0, int? long}) {
    HistoryEntry focus(int round, int start) => entry(
      SessionType.focus,
      round,
      from + start,
      from + start + 25,
      cycle: from,
    );
    HistoryEntry shortBreak(int round, int start) => entry(
      SessionType.shortBreak,
      round,
      from + start,
      from + start + 5,
      cycle: from,
    );
    return [
      focus(1, 0),
      shortBreak(1, 25),
      focus(2, 30),
      shortBreak(2, 55),
      focus(3, 60),
      shortBreak(3, 85),
      focus(4, 90),
      entry(SessionType.longBreak, 4, from + 115, from + 130, cycle: from),
    ];
  }

  Cycle cycleOf(List<HistoryEntry> rows) => groupCycles(rows).single;

  group('cycles', () {
    test('a full cycle adds up and is complete', () {
      final cycle = cycleOf(fullCycle());
      expect(cycle.isComplete, isTrue);
      expect(cycle.completedRounds, {1, 2, 3, 4});
      expect(cycle.focusSec, 100 * 60);
      expect(cycle.breakSec, 30 * 60);
      expect(cycle.wallSec, 130 * 60);
      expect(cycle.plannedSec, 130 * 60);
    });

    test('a cycle with rounds missing is partial', () {
      final cycle = cycleOf(fullCycle().take(4).toList());
      expect(cycle.isComplete, isFalse);
      expect(cycle.completedRounds, {1, 2});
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
      final cycle = cycleOf(rows);
      expect(cycle.isComplete, isFalse);
      expect(cycle.completedRounds, {1, 3, 4});
      // The 3 minutes it ran still count as focus time.
      expect(cycle.focusSec, (25 + 3 + 25 + 25) * 60);
    });

    test('the span runs from the first start to the last end', () {
      final cycle = cycleOf([
        entry(SessionType.focus, 1, 0, 30, cycle: 0, run: 25, planned: 25),
        entry(SessionType.shortBreak, 1, 32, 37, cycle: 0),
      ]);
      expect(cycle.wallSec, 37 * 60);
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
      final days = groupHistory(groupCycles(rows));
      expect(days.map((day) => day.day), [DateTime(2026, 12, 10)]);
      expect(days.single.cycles, hasLength(1));
    });

    test('days and the cycles in them are listed newest first', () {
      final rows = [
        ...fullCycle(),
        ...fullCycle(from: 200),
        ...fullCycle(from: 24 * 60),
      ];
      final days = groupHistory(groupCycles(rows));
      expect(days.map((day) => day.day), [
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 10),
      ]);
      expect(days.last.cycles.map((cycle) => cycle.startMs), [
        t0 + 200 * _min,
        t0,
      ]);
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

    // [n] one-row cycles, one per day, each starting at [hour].
    List<HistoryEntry> focusRows(
      int count, {
      SessionOutcome outcome = SessionOutcome.completed,
      int hour = 9,
    }) => [
      for (var index = 0; index < count; index++)
        entry(
          SessionType.focus,
          1,
          index * 1440 + (hour - 9) * 60,
          index * 1440 + (hour - 9) * 60 + 25,
          cycle: index * 1440,
          outcome: outcome,
        ),
    ];

    test('nothing shows without data', () {
      expect(insights([]), isEmpty);
    });

    test('cycle length needs 3 complete cycles', () {
      final two = [...fullCycle(), ...fullCycle(from: 200)];
      expect(
        insights(two).where((line) => line.startsWith('Cycles take')),
        isEmpty,
      );
      final three = [...two, ...fullCycle(from: 400)];
      expect(
        insights(three),
        contains('Cycles take 2h 10m on average (planned 2h 10m)'),
      );
    });

    test('finish rate needs 10 started focus rounds', () {
      List<HistoryEntry> rows(int count) => [
        ...focusRows(count - 2),
        ...focusRows(2, outcome: SessionOutcome.stopped).map(
          (row) => entry(
            SessionType.focus,
            1,
            5000 + row.completedAtMs ~/ _min,
            5025 + row.completedAtMs ~/ _min,
            cycle: 5000 + row.completedAtMs ~/ _min,
            outcome: SessionOutcome.stopped,
          ),
        ),
      ];
      expect(
        insights(rows(9)).where((line) => line.startsWith('You finished')),
        isEmpty,
      );
      expect(
        insights(rows(10)),
        contains('You finished 80% of the focus rounds you started'),
      );
    });

    test('busiest hours need 10 finished sessions', () {
      expect(
        insights(focusRows(9, hour: 10))
            .where((line) => line.startsWith('Most of')),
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
      List<HistoryEntry> breaks(int count, int skipped) => [
        for (var index = 0; index < count; index++)
          entry(
            SessionType.shortBreak,
            1,
            index * 60,
            index * 60 + 5,
            cycle: index * 60,
            outcome: index < skipped
                ? SessionOutcome.skipped
                : SessionOutcome.completed,
          ),
      ];
      expect(
        insights(breaks(9, 4)).where((line) => line.contains('skip')),
        isEmpty,
      );
      expect(
        insights(breaks(10, 0)).where((line) => line.contains('skip')),
        isEmpty,
      );
      expect(insights(breaks(10, 4)), contains('You skip 40% of breaks'));
    });

    test('week against week needs a non-empty last week', () {
      // Now is Thursday 10 Dec: this week starts Mon 7, last week Mon 30 Nov.
      expect(
        insights([], days: {'2026-12-08': (sec: 3600, sessions: 1)}),
        isEmpty,
      );
      expect(
        insights(
          [],
          days: {
            '2026-12-08': (sec: 6 * 3600 + 20 * 60, sessions: 5),
            '2026-12-02': (sec: 5 * 3600 + 10 * 60, sessions: 4),
          },
        ),
        ['This week 6h 20m vs last week 5h 10m (+23%)'],
      );
    });

    test('best weekday needs 14 days of history', () {
      // Tuesdays 17 and 24 Nov carry the focus, before the last two weeks.
      final days = {
        '2026-11-17': (sec: 7200, sessions: 3),
        '2026-11-24': (sec: 7200, sessions: 3),
        '2026-11-19': (sec: 1800, sessions: 1),
      };
      expect(insights([], days: days), ['Best weekday: Tue']);
      // Only 13 days since the first focus day.
      expect(
        insights([], days: {'2026-11-28': (sec: 7200, sessions: 3)}),
        isEmpty,
      );
    });

    test('paused time needs 10 started focus rounds', () {
      List<HistoryEntry> rows(int count) => [
        for (var index = 0; index < count; index++)
          entry(
            SessionType.focus,
            1,
            index * 120,
            index * 120 + 29,
            cycle: index * 120,
            run: 25,
            planned: 25,
          ),
      ];
      expect(
        insights(rows(9)).where((line) => line.contains('paused')),
        isEmpty,
      );
      expect(insights(rows(10)), contains('About 4m paused per focus session'));
    });

    test('waiting before focus needs 10 breaks and a minute on average', () {
      // Each cycle has one 5m break, then focus after [waitMin].
      List<HistoryEntry> rows(int count, {int waitMin = 3}) => [
        for (var index = 0; index < count; index++) ...[
          entry(
            SessionType.shortBreak,
            1,
            index * 60,
            index * 60 + 5,
            cycle: index * 60,
          ),
          entry(
            SessionType.focus,
            2,
            index * 60 + 5 + waitMin,
            index * 60 + 30 + waitMin,
            cycle: index * 60,
          ),
        ],
      ];
      Iterable<String> waits(List<HistoryEntry> rows) =>
          insights(rows).where((line) => line.startsWith('You wait'));
      expect(waits(rows(9)), isEmpty);
      expect(waits(rows(10, waitMin: 0)), isEmpty);
      expect(waits(rows(10)), [
        'You wait 3m on average before starting focus after a break',
      ]);
    });

    test('a usual round count needs 60% of 3 or more cycles', () {
      List<HistoryEntry> cycles(List<int> rounds) => [
        for (var index = 0; index < rounds.length; index++)
          for (var round = 1; round <= rounds[index]; round++)
            entry(
              SessionType.focus,
              round,
              index * 500 + round * 30,
              index * 500 + round * 30 + 25,
              cycle: index * 500,
            ),
      ];
      expect(
        insights(cycles([3, 3, 2])),
        contains('You usually finish 3 rounds'),
      );
      expect(
        insights(cycles([3, 2, 1])).where((line) => line.contains('usually')),
        isEmpty,
      );
      expect(
        insights(cycles([3, 3])).where((line) => line.contains('usually')),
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
            '2026-12-08': (sec: 7200, sessions: 4),
            '2026-12-02': (sec: 3600, sessions: 2),
          },
        ),
        hasLength(3),
      );
    });
  });
}

String _key(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
