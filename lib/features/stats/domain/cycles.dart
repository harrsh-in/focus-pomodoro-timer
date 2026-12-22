import 'dart:math' as math;

import '../../../core/utils/time_formatter.dart';
import '../../timer/domain/timer_models.dart';
import '../data/stats_repository.dart';
import 'heatmap.dart';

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

  int get totalRounds => intervals.last.totalRounds ?? 0;

  /// Rounds whose focus ran to the end.
  Set<int> get completedRounds => {
    for (final e in intervals)
      if (e.sessionType == SessionType.focus &&
          e.outcome == SessionOutcome.completed &&
          e.roundNumber != null)
        e.roundNumber!,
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
      .fold(0, (sum, e) => sum + _pausedIn(e));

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

int _pausedIn(HistoryEntry e) =>
    math.max(0, (e.completedAtMs - e.startedAtMs!) ~/ 1000 - e.durationSec);

/// One row of the History list: a cycle, or an old row that has no cycle.
sealed class HistoryItem {
  /// Newest first within a day.
  int get sortMs;
}

class CycleItem extends HistoryItem {
  CycleItem(this.cycle);

  final Cycle cycle;

  @override
  int get sortMs => cycle.startMs;
}

class SessionItem extends HistoryItem {
  SessionItem(this.entry);

  final HistoryEntry entry;

  @override
  int get sortMs => entry.completedAtMs;
}

class HistoryDay {
  const HistoryDay(this.day, this.items);

  final DateTime day;
  final List<HistoryItem> items;
}

/// Cycles from rows that carry a cycle key. Older rows have none.
List<Cycle> groupCycles(List<HistoryEntry> intervals) {
  final byKey = <int, List<HistoryEntry>>{};
  for (final e in intervals) {
    final key = e.cycleStartMs;
    if (key != null) (byKey[key] ??= []).add(e);
  }
  return [
    for (final MapEntry(:key, :value) in byKey.entries) Cycle(key, value),
  ];
}

/// Days newest first. A cycle is listed under the day it started, even if it
/// ran past midnight. Rows saved before cycles existed are not guessed into
/// cycles: they show as plain focus sessions under their own day.
List<HistoryDay> groupHistory(
  List<Cycle> cycles,
  List<HistoryEntry> intervals,
) {
  final byDay = <DateTime, List<HistoryItem>>{};
  void add(DateTime at, HistoryItem item) =>
      (byDay[DateTime(at.year, at.month, at.day)] ??= []).add(item);

  for (final c in cycles) {
    add(DateTime.fromMillisecondsSinceEpoch(c.startMs), CycleItem(c));
  }
  for (final e in intervals) {
    if (e.cycleStartMs == null &&
        e.sessionType == SessionType.focus &&
        e.outcome == SessionOutcome.completed) {
      add(DateTime.parse(e.localDayKey), SessionItem(e));
    }
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      HistoryDay(
        day,
        byDay[day]!..sort((a, b) => b.sortMs.compareTo(a.sortMs)),
      ),
  ];
}

// Minimum data before an insight is shown.
const _minCycles = 3;
const _minIntervals = 10;
const _minDays = 14;
const _usualShare = 0.6;
const _maxInsights = 3;

/// Short sentences about the last 30 days. Each needs enough data, so none
/// shows on a thin history; at most [_maxInsights], in this order.
List<String> buildInsights({
  required List<Cycle> cycles,
  required List<HistoryEntry> intervals,
  required Map<String, DayFocus> dayTotals,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  String dur(int sec) => formatDuration(Duration(seconds: sec));
  double avg(Iterable<int> values) =>
      values.fold(0, (a, b) => a + b) / values.length;

  final focus = intervals
      .where((e) => e.sessionType == SessionType.focus)
      .toList();
  final started = focus.where((e) => e.startedAtMs != null).toList();
  final breaks = intervals
      .where((e) => e.sessionType != SessionType.focus)
      .toList();
  final completedFocus = focus
      .where((e) => e.outcome == SessionOutcome.completed)
      .toList();
  final fullCycles = cycles.where((c) => c.isComplete).toList();

  final lines = <String?>[
    _weekVsWeek(dayTotals, today, dur),
    if (fullCycles.length >= _minCycles)
      'Cycles take ${dur(avg(fullCycles.map((c) => c.wallSec)).round())} on '
          'average (planned ${dur(avg(fullCycles.map((c) => c.plannedSec)).round())})',
    if (started.length >= _minIntervals)
      'You finished ${(100 * started.where((e) => e.outcome == SessionOutcome.completed).length / started.length).round()}% '
          'of the focus rounds you started',
    if (completedFocus.length >= _minIntervals) _busiestHours(completedFocus),
    _bestWeekday(dayTotals, today),
    if (breaks.length >= _minIntervals) _skippedBreaks(breaks),
    _waitBeforeFocus(cycles, dur),
    if (started.length >= _minIntervals) _pausedPerSession(started, dur),
    if (cycles.length >= _minCycles) _usuallyFinish(cycles),
  ];
  return lines.whereType<String>().take(_maxInsights).toList();
}

/// Week to date against the whole week before.
String? _weekVsWeek(
  Map<String, DayFocus> dayTotals,
  DateTime today,
  String Function(int) dur,
) {
  final thisMonday = mondayOf(today);
  final lastMonday = DateTime(
    thisMonday.year,
    thisMonday.month,
    thisMonday.day - 7,
  );
  var thisWeek = 0;
  var lastWeek = 0;
  for (final MapEntry(:key, :value) in dayTotals.entries) {
    final day = DateTime.parse(key);
    if (!day.isBefore(thisMonday)) {
      thisWeek += value.sec;
    } else if (!day.isBefore(lastMonday)) {
      lastWeek += value.sec;
    }
  }
  if (lastWeek == 0) return null;
  final change = ((thisWeek - lastWeek) * 100 / lastWeek).round();
  return 'This week ${dur(thisWeek)} vs last week ${dur(lastWeek)} '
      '(${change >= 0 ? '+' : ''}$change%)';
}

/// Two-hour window with the most finished focus, by estimated start. Of two
/// equal windows, the one whose first hour is busier wins.
String _busiestHours(List<HistoryEntry> completedFocus) {
  final byHour = List.filled(24, 0);
  for (final e in completedFocus) {
    byHour[e.start.hour] += e.durationSec;
  }
  var from = 0;
  for (var h = 1; h < 24; h++) {
    final total = byHour[h] + byHour[(h + 1) % 24];
    final bestTotal = byHour[from] + byHour[(from + 1) % 24];
    if (total > bestTotal || (total == bestTotal && byHour[h] > byHour[from])) {
      from = h;
    }
  }
  String ampm(int h) => h < 12 ? 'am' : 'pm';
  int clock(int h) => h % 12 == 0 ? 12 : h % 12;
  final to = (from + 2) % 24;
  final range = ampm(from) == ampm(to)
      ? '${clock(from)}–${clock(to)} ${ampm(to)}'
      : '${clock(from)} ${ampm(from)}–${clock(to)} ${ampm(to)}';
  return 'Most of your focus happens $range';
}

/// Weekday with the highest average focus since the first focus day.
String? _bestWeekday(Map<String, DayFocus> dayTotals, DateTime today) {
  if (dayTotals.isEmpty) return null;
  final first = dayTotals.keys
      .map(DateTime.parse)
      .reduce((a, b) => a.isBefore(b) ? a : b);
  if (today.difference(first).inDays + 1 < _minDays) return null;
  final seconds = List.filled(7, 0);
  final occurrences = List.filled(7, 0);
  for (
    var d = first;
    !d.isAfter(today);
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    occurrences[d.weekday - 1]++;
    seconds[d.weekday - 1] +=
        dayTotals[FocusSessionRecord.formatDayKey(d)]?.sec ?? 0;
  }
  var best = 0;
  for (var i = 1; i < 7; i++) {
    if (seconds[i] / occurrences[i] > seconds[best] / occurrences[best]) {
      best = i;
    }
  }
  if (seconds[best] == 0) return null;
  final monday = mondayOf(today);
  final name = weekdayShort(
    DateTime(monday.year, monday.month, monday.day + best),
  );
  return 'Best weekday: $name';
}

String? _skippedBreaks(List<HistoryEntry> breaks) {
  final skipped = breaks.where((e) => e.outcome == SessionOutcome.skipped);
  if (skipped.isEmpty) return null;
  return 'You skip ${(100 * skipped.length / breaks.length).round()}% of breaks';
}

/// Average gap between a break ending and the next focus starting.
String? _waitBeforeFocus(List<Cycle> cycles, String Function(int) dur) {
  final waits = <int>[];
  for (final c in cycles) {
    for (var i = 1; i < c.intervals.length; i++) {
      final prev = c.intervals[i - 1];
      final next = c.intervals[i];
      if (prev.sessionType != SessionType.focus &&
          next.sessionType == SessionType.focus &&
          next.startedAtMs != null) {
        waits.add(
          math.max(0, (next.startedAtMs! - prev.completedAtMs) ~/ 1000),
        );
      }
    }
  }
  if (waits.length < _minIntervals) return null;
  final average = waits.fold(0, (a, b) => a + b) / waits.length;
  if (average < 60) return null;
  return 'You wait ${dur(average.round())} on average before starting focus '
      'after a break';
}

String? _pausedPerSession(
  List<HistoryEntry> started,
  String Function(int) dur,
) {
  final average =
      started.fold(0, (sum, e) => sum + _pausedIn(e)) / started.length;
  if (average < 60) return null;
  return 'About ${dur(average.round())} paused per focus session';
}

/// The usual number of finished rounds, if one value covers most cycles.
String? _usuallyFinish(List<Cycle> cycles) {
  final counts = <int, int>{};
  for (final c in cycles) {
    final rounds = c.completedRounds.length;
    counts[rounds] = (counts[rounds] ?? 0) + 1;
  }
  final top = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (top.key == 0 || top.value / cycles.length < _usualShare) return null;
  return 'You usually finish ${top.key} ${top.key == 1 ? 'round' : 'rounds'}';
}
