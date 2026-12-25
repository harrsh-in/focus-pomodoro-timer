import 'dart:math' as math;

import '../../../core/domain/timer_models.dart';
import 'stats_models.dart';

// The intervals that share one `cycle_start_ms`, oldest first.
class Cycle {
  Cycle(this.startMs, List<HistoryEntry> entries)
    : intervals = ([...entries]..sort(_byTime));

  final int startMs;
  final List<HistoryEntry> intervals;

  static int _byTime(HistoryEntry first, HistoryEntry second) =>
      first.startMs.compareTo(second.startMs);

  int get endMs =>
      intervals.map((entry) => entry.completedAtMs).reduce(math.max);

  // Start to end, whatever happened in between. Never negative, so a changed phone clock cannot make it so.
  int get wallSec => math.max(0, (endMs - startMs) ~/ 1000);

  int get totalRounds => intervals.last.totalRounds;

  // Rounds whose focus ran to the end.
  Set<int> get completedRounds => {
    for (final entry in intervals)
      if (entry.sessionType == SessionType.focus &&
          entry.outcome == SessionOutcome.completed)
        entry.roundNumber,
  };

  // Focus rounds 1..N all finished and the last interval is the long break (finished or skipped).
  bool get isComplete {
    final last = intervals.last;
    return last.sessionType == SessionType.longBreak &&
        last.outcome != SessionOutcome.stopped &&
        totalRounds > 0 &&
        {for (var round = 1; round <= totalRounds; round++) round}
            .difference(completedRounds)
            .isEmpty;
  }

  int get plannedSec =>
      intervals.fold(0, (sum, entry) => sum + entry.plannedSec);

  int _runSec(bool focus) => intervals
      .where((entry) => (entry.sessionType == SessionType.focus) == focus)
      .fold(0, (sum, entry) => sum + entry.durationSec);

  // Time run in focus intervals, finished or not.
  int get focusSec => _runSec(true);

  int get breakSec => _runSec(false);
}

// Seconds a started interval spent paused: its start to end, minus the time it ran.
int pausedSecOf(HistoryEntry entry) => math.max(
  0,
  (entry.completedAtMs - entry.startMs) ~/ 1000 - entry.durationSec,
);

// One cycle per `cycle_start_ms`.
List<Cycle> groupCycles(List<HistoryEntry> intervals) {
  final byKey = <int, List<HistoryEntry>>{};
  for (final entry in intervals) {
    (byKey[entry.cycleStartMs] ??= []).add(entry);
  }
  return [
    for (final MapEntry(:key, :value) in byKey.entries) Cycle(key, value),
  ];
}
