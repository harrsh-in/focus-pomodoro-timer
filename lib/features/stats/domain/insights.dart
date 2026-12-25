import 'dart:math' as math;

import '../../../core/domain/timer_models.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/time_formatter.dart';
import 'cycle.dart';
import 'heatmap.dart';
import 'stats_models.dart';

// Minimum data before an insight is shown.
const _minCycles = 3;
const _minIntervals = 10;
const _minDays = 14;
const _usualShare = 0.6;
const _maxInsights = 3;

// Short sentences about the last 30 days. Each needs enough data, so none shows on a thin history; at most [_maxInsights], in this order.
List<String> buildInsights({
  required List<Cycle> cycles,
  required List<HistoryEntry> intervals,
  required Map<String, DayFocus> dayTotals,
  required DateTime now,
}) {
  final today = dateOnly(now);
  String format(int sec) => formatDuration(Duration(seconds: sec));
  double averageOf(Iterable<int> values) =>
      values.fold(0, (sum, value) => sum + value) / values.length;

  final focus = intervals
      .where((entry) => entry.sessionType == SessionType.focus)
      .toList();
  final started = focus.where((entry) => entry.startedAtMs != null).toList();
  final breaks = intervals
      .where((entry) => entry.sessionType != SessionType.focus)
      .toList();
  final workedFocus = focus.where((entry) => entry.durationSec > 0).toList();
  final fullCycles = cycles.where((cycle) => cycle.isComplete).toList();

  final lines = <String?>[
    _weekVsWeek(dayTotals, today, format),
    if (fullCycles.length >= _minCycles)
      'Cycles take ${format(averageOf(fullCycles.map((cycle) => cycle.wallSec)).round())} on average (planned ${format(averageOf(fullCycles.map((cycle) => cycle.plannedSec)).round())})',
    if (started.length >= _minIntervals)
      'You finished ${(100 * started.where((entry) => entry.outcome == SessionOutcome.completed).length / started.length).round()}% of the focus rounds you started',
    if (workedFocus.length >= _minIntervals) _busiestHours(workedFocus),
    _bestWeekday(dayTotals, today),
    if (breaks.length >= _minIntervals) _skippedBreaks(breaks),
    _waitBeforeFocus(cycles, format),
    if (started.length >= _minIntervals) _pausedPerSession(started, format),
    if (cycles.length >= _minCycles) _usuallyFinish(cycles),
  ];
  return lines.whereType<String>().take(_maxInsights).toList();
}

// Week to date against the whole week before.
String? _weekVsWeek(
  Map<String, DayFocus> dayTotals,
  DateTime today,
  String Function(int) format,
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
  return 'This week ${format(thisWeek)} vs last week ${format(lastWeek)} (${change >= 0 ? '+' : ''}$change%)';
}

// Two-hour window with the most focus, by estimated start. Of two equal windows, the one whose first hour is busier wins.
String _busiestHours(List<HistoryEntry> workedFocus) {
  final byHour = List.filled(24, 0);
  for (final entry in workedFocus) {
    byHour[entry.start.hour] += entry.durationSec;
  }
  var from = 0;
  for (var hour = 1; hour < 24; hour++) {
    final total = byHour[hour] + byHour[(hour + 1) % 24];
    final bestTotal = byHour[from] + byHour[(from + 1) % 24];
    if (total > bestTotal ||
        (total == bestTotal && byHour[hour] > byHour[from])) {
      from = hour;
    }
  }
  String ampm(int hour) => hour < 12 ? 'am' : 'pm';
  int clock(int hour) => hour % 12 == 0 ? 12 : hour % 12;
  final to = (from + 2) % 24;
  final range = ampm(from) == ampm(to)
      ? '${clock(from)}–${clock(to)} ${ampm(to)}'
      : '${clock(from)} ${ampm(from)}–${clock(to)} ${ampm(to)}';
  return 'Most of your focus happens $range';
}

// Weekday with the highest average focus since the first focus day.
String? _bestWeekday(Map<String, DayFocus> dayTotals, DateTime today) {
  if (dayTotals.isEmpty) return null;
  final first = dayTotals.keys
      .map(DateTime.parse)
      .reduce((earliest, day) => day.isBefore(earliest) ? day : earliest);
  if (today.difference(first).inDays + 1 < _minDays) return null;
  final seconds = List.filled(7, 0);
  final occurrences = List.filled(7, 0);
  for (
    var day = first;
    !day.isAfter(today);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    occurrences[day.weekday - 1]++;
    seconds[day.weekday - 1] +=
        dayTotals[FocusSessionRecord.formatDayKey(day)]?.sec ?? 0;
  }
  var best = 0;
  for (var weekday = 1; weekday < 7; weekday++) {
    if (seconds[weekday] / occurrences[weekday] >
        seconds[best] / occurrences[best]) {
      best = weekday;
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
  final skipped = breaks.where(
    (entry) => entry.outcome == SessionOutcome.skipped,
  );
  if (skipped.isEmpty) return null;
  return 'You skip ${(100 * skipped.length / breaks.length).round()}% of breaks';
}

// Average gap between a break ending and the next focus starting.
String? _waitBeforeFocus(List<Cycle> cycles, String Function(int) format) {
  final waits = <int>[];
  for (final cycle in cycles) {
    for (var index = 1; index < cycle.intervals.length; index++) {
      final previous = cycle.intervals[index - 1];
      final next = cycle.intervals[index];
      final startedAtMs = next.startedAtMs;
      if (previous.sessionType != SessionType.focus &&
          next.sessionType == SessionType.focus &&
          startedAtMs != null) {
        waits.add(math.max(0, (startedAtMs - previous.completedAtMs) ~/ 1000));
      }
    }
  }
  if (waits.length < _minIntervals) return null;
  final average = waits.fold(0, (sum, wait) => sum + wait) / waits.length;
  if (average < 60) return null;
  return 'You wait ${format(average.round())} on average before starting focus after a break';
}

String? _pausedPerSession(
  List<HistoryEntry> started,
  String Function(int) format,
) {
  final average =
      started.fold(0, (sum, entry) => sum + pausedSecOf(entry)) /
      started.length;
  if (average < 60) return null;
  return 'About ${format(average.round())} paused per focus session';
}

// The usual number of finished rounds, if one value covers most cycles.
String? _usuallyFinish(List<Cycle> cycles) {
  final counts = <int, int>{};
  for (final cycle in cycles) {
    final rounds = cycle.completedRounds.length;
    counts[rounds] = (counts[rounds] ?? 0) + 1;
  }
  final top = counts.entries.reduce(
    (best, entry) => entry.value > best.value ? entry : best,
  );
  if (top.key == 0 || top.value / cycles.length < _usualShare) return null;
  return 'You usually finish ${countOf(top.key, 'round')}';
}
