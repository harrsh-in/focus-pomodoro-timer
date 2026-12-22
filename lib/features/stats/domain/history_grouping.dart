import 'cycle.dart';

/// The cycles that began on one local day, newest first.
class HistoryDay {
  const HistoryDay(this.day, this.cycles);

  final DateTime day;
  final List<Cycle> cycles;
}

/// Days newest first. A cycle is listed under the day it started, even if it
/// ran past midnight.
List<HistoryDay> groupHistory(List<Cycle> cycles) {
  final byDay = <DateTime, List<Cycle>>{};
  for (final c in cycles) {
    final at = DateTime.fromMillisecondsSinceEpoch(c.startMs);
    (byDay[DateTime(at.year, at.month, at.day)] ??= []).add(c);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      HistoryDay(
        day,
        byDay[day]!..sort((a, b) => b.startMs.compareTo(a.startMs)),
      ),
  ];
}
