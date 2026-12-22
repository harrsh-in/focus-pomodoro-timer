import 'dart:math' as math;

import '../../timer/domain/timer_models.dart';
import 'stats_models.dart';

/// The intervals that share one `cycle_start_ms`, oldest first.
class Cycle {
  Cycle(this.startMs, List<HistoryEntry> entries)
    : intervals = ([...entries]..sort(_byTime));

  final int startMs;
  final List<HistoryEntry> intervals;

  static int _startOf(HistoryEntry e) => e.startedAtMs ?? e.completedAtMs;

  static int _byTime(HistoryEntry a, HistoryEntry b) =>
      _startOf(a).compareTo(_startOf(b));

  int get endMs => intervals.map((e) => e.completedAtMs).reduce(math.max);

  /// Start to end, whatever happened in between. Never negative, so a
  /// changed phone clock cannot make it so.
  int get wallSec => math.max(0, (endMs - startMs) ~/ 1000);

  int get totalRounds => intervals.last.totalRounds;

  /// Rounds whose focus ran to the end.
  Set<int> get completedRounds => {
    for (final e in intervals)
      if (e.sessionType == SessionType.focus &&
          e.outcome == SessionOutcome.completed)
        e.roundNumber,
  };

  /// Focus rounds 1..N all finished and the last interval is the long break
  /// (finished or skipped).
  bool get isComplete {
    final last = intervals.last;
    return last.sessionType == SessionType.longBreak &&
        last.outcome != SessionOutcome.stopped &&
        totalRounds > 0 &&
        {for (var i = 1; i <= totalRounds; i++) i}
            .difference(completedRounds)
            .isEmpty;
  }

  /// Rounds or lengths changed part-way through.
  bool get settingsChanged {
    final lengths = <SessionType, Set<int>>{};
    for (final e in intervals) {
      (lengths[e.sessionType] ??= {}).add(e.plannedSec);
    }
    return intervals.map((e) => e.totalRounds).toSet().length > 1 ||
        lengths.values.any((l) => l.length > 1);
  }

  int get plannedSec => intervals.fold(0, (sum, e) => sum + e.plannedSec);

  int _runSec(bool focus) => intervals
      .where((e) => (e.sessionType == SessionType.focus) == focus)
      .fold(0, (sum, e) => sum + e.durationSec);

  /// Time run in focus intervals, finished or not.
  int get focusSec => _runSec(true);

  int get breakSec => _runSec(false);

  /// Start to end of each started interval, minus the time it ran.
  int get pausedSec => intervals
      .where((e) => e.startedAtMs != null)
      .fold(0, (sum, e) => sum + pausedSecOf(e));

  /// Gaps between one interval ending and the next starting.
  int get waitingSec {
    var total = 0;
    for (var i = 1; i < intervals.length; i++) {
      total += math.max(
        0,
        (_startOf(intervals[i]) - intervals[i - 1].completedAtMs) ~/ 1000,
      );
    }
    return total;
  }
}

/// Seconds a started interval spent paused: its start to end, minus the time
/// it ran.
int pausedSecOf(HistoryEntry e) =>
    math.max(0, (e.completedAtMs - e.startedAtMs!) ~/ 1000 - e.durationSec);

/// One cycle per `cycle_start_ms`.
List<Cycle> groupCycles(List<HistoryEntry> intervals) {
  final byKey = <int, List<HistoryEntry>>{};
  for (final e in intervals) {
    (byKey[e.cycleStartMs] ??= []).add(e);
  }
  return [
    for (final MapEntry(:key, :value) in byKey.entries) Cycle(key, value),
  ];
}
