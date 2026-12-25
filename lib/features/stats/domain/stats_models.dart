import '../../../core/domain/timer_models.dart';

// Focus seconds and session count of one day.
typedef DayFocus = ({int sec, int sessions});

class DayTotal {
  const DayTotal({required this.day, required this.focusSec});

  final DateTime day;
  final int focusSec;
}

class TagTotal {
  const TagTotal({
    required this.tagId,
    required this.name,
    required this.colorHex,
    required this.focusSec,
  });

  final String? tagId;
  final String name;
  final int? colorHex;
  final int focusSec;
}

// One stored interval of any type and outcome.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.sessionType,
    required this.outcome,
    required this.tagName,
    required this.tagColorHex,
    required this.durationSec,
    required this.plannedSec,
    required this.completedAtMs,
    required this.localDayKey,
    required this.startedAtMs,
    required this.cycleStartMs,
    required this.roundNumber,
    required this.totalRounds,
  });

  final String id;
  final SessionType sessionType;
  final SessionOutcome outcome;
  final String? tagName;
  final int? tagColorHex;

  // Time actually run.
  final int durationSec;
  final int plannedSec;

  // When the interval ended.
  final int completedAtMs;
  final String localDayKey;
  final int cycleStartMs;
  final int roundNumber;
  final int totalRounds;

  // First Start of the interval; null when it was skipped before it started.
  final int? startedAtMs;

  // Focus time that ran counts whatever the outcome. The same rule as the filter in StatsRepository.
  bool get countsInStats => sessionType == SessionType.focus && durationSec > 0;

  // The start, or the end for an interval that never started.
  int get startMs => startedAtMs ?? completedAtMs;

  DateTime get start => DateTime.fromMillisecondsSinceEpoch(startMs);
}

class StatsSummary {
  const StatsSummary({
    required this.todayFocusSec,
    required this.todaySessions,
    required this.streakDays,
    required this.lastSevenDays,
    required this.tagBreakdown,
    required this.intervals,
    required this.dayTotals,
  });

  final int todayFocusSec;
  final int todaySessions;
  final int streakDays;

  // Oldest first, ending today.
  final List<DayTotal> lastSevenDays;

  // Focus time per tag over [lastSevenDays], largest first.
  final List<TagTotal> tagBreakdown;

  // Every interval of the cycles that began in the last history window, of any type and outcome, most recent first.
  final List<HistoryEntry> intervals;

  // Focus seconds and session count for every day with focus, by day key.
  final Map<String, DayFocus> dayTotals;
}
