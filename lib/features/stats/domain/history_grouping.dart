import '../../../core/utils/date_only.dart';
import 'cycle.dart';

// The cycles that began on one local day, newest first.
class HistoryDay {
  const HistoryDay(this.day, this.cycles);

  final DateTime day;
  final List<Cycle> cycles;
}

// Days newest first. A cycle is listed under the day it started, even if it ran past midnight.
List<HistoryDay> groupHistory(List<Cycle> cycles) {
  final byDay = <DateTime, List<Cycle>>{};
  for (final cycle in cycles) {
    final at = DateTime.fromMillisecondsSinceEpoch(cycle.startMs);
    (byDay[dateOnly(at)] ??= []).add(cycle);
  }
  return [
    for (final MapEntry(:key, :value) in byDay.entries)
      HistoryDay(
        key,
        value..sort((first, second) => second.startMs.compareTo(first.startMs)),
      ),
  ]..sort((first, second) => second.day.compareTo(first.day));
}
