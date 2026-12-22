import 'package:sqflite/sqflite.dart';

import '../../timer/domain/timer_models.dart';

typedef DayFocus = ({int sec, int n});

class DayTotal {
  final DateTime day;
  final int focusSec;

  const DayTotal({required this.day, required this.focusSec});
}

class TagTotal {
  final String? tagId;
  final String name;
  final int? colorHex;
  final int focusSec;

  const TagTotal({
    required this.tagId,
    required this.name,
    required this.colorHex,
    required this.focusSec,
  });
}

/// One stored interval of any type and outcome.
class HistoryEntry {
  final String id;
  final SessionType sessionType;
  final SessionOutcome outcome;
  final String? tagName;
  final int? tagColorHex;

  /// Time actually run.
  final int durationSec;
  final int plannedSec;

  /// When the interval ended.
  final int completedAtMs;
  final String localDayKey;
  final int? cycleStartMs;
  final int? roundNumber;
  final int? totalRounds;

  /// First Start of the interval; null for rows saved before it was stored.
  final int? startedAtMs;

  /// Old rows have no start: it is estimated as end minus length, which
  /// ignores pauses.
  bool get startIsEstimate => startedAtMs == null;

  DateTime get start => DateTime.fromMillisecondsSinceEpoch(
    startedAtMs ?? completedAtMs - durationSec * Duration.millisecondsPerSecond,
  );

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
}

class StatsSummary {
  final int todayFocusSec;
  final int todaySessions;
  final int streakDays;

  /// Oldest first, ending today.
  final List<DayTotal> lastSevenDays;

  /// Focus time per tag over [lastSevenDays], largest first.
  final List<TagTotal> tagBreakdown;

  /// Every interval of the last [StatsRepository.historyDays] days, of any
  /// type and outcome, most recent first.
  final List<HistoryEntry> intervals;

  /// Focus seconds and session count for every day with focus, by day key.
  final Map<String, DayFocus> dayTotals;

  const StatsSummary({
    required this.todayFocusSec,
    required this.todaySessions,
    required this.streakDays,
    required this.lastSevenDays,
    required this.tagBreakdown,
    required this.intervals,
    required this.dayTotals,
  });
}

/// Read model over completed focus sessions. Breaks, skipped and stopped
/// intervals are excluded.
class StatsRepository {
  final Database _db;

  const StatsRepository(this._db);

  static const historyDays = 30;

  /// Every total, streak and list in the app must use this filter: the table
  /// also holds skipped and stopped intervals and breaks.
  static const _focus = "session_type = 'focus' AND outcome = 'completed'";

  Future<StatsSummary> load(DateTime localNow) async {
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final todayKey = FocusSessionRecord.formatDayKey(today);
    final weekDays = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];

    final dayRows = await _db.rawQuery(
      'SELECT local_day_key, SUM(actual_duration_sec) AS sec, COUNT(*) AS n '
      'FROM focus_sessions WHERE $_focus GROUP BY local_day_key',
    );
    final dayTotals = {
      for (final r in dayRows)
        r['local_day_key']! as String: (
          sec: r['sec']! as int,
          n: r['n']! as int,
        ),
    };
    final secByDay = {
      for (final MapEntry(:key, :value) in dayTotals.entries) key: value.sec,
    };

    final tagRows = await _db.rawQuery(
      'SELECT f.tag_id, t.name, t.color_hex, '
      'SUM(f.actual_duration_sec) AS sec '
      'FROM focus_sessions f LEFT JOIN tags t ON t.id = f.tag_id '
      'WHERE f.$_focus AND f.local_day_key >= ? '
      'GROUP BY f.tag_id ORDER BY sec DESC',
      [FocusSessionRecord.formatDayKey(weekDays.first)],
    );

    // The one query without the _focus filter: History lists skipped and
    // stopped intervals and breaks too. Nothing here may feed a total.
    final since = DateTime(
      today.year,
      today.month,
      today.day - historyDays + 1,
    );
    final historyRows = await _db.rawQuery(
      '$_entrySelect WHERE f.completed_at_ms >= ? '
      'ORDER BY f.completed_at_ms DESC',
      [since.millisecondsSinceEpoch],
    );

    return StatsSummary(
      todayFocusSec: secByDay[todayKey] ?? 0,
      todaySessions: dayTotals[todayKey]?.n ?? 0,
      streakDays: _streak(today, secByDay.keys.toSet()),
      lastSevenDays: [
        for (final day in weekDays)
          DayTotal(
            day: day,
            focusSec: secByDay[FocusSessionRecord.formatDayKey(day)] ?? 0,
          ),
      ],
      tagBreakdown: [
        for (final r in tagRows)
          TagTotal(
            tagId: r['tag_id'] as String?,
            name: (r['name'] as String?) ?? 'No tag',
            colorHex: r['color_hex'] as int?,
            focusSec: r['sec']! as int,
          ),
      ],
      intervals: historyRows.map(_entry).toList(),
      dayTotals: dayTotals,
    );
  }

  /// One day's completed focus sessions, newest first.
  Future<List<HistoryEntry>> dayDetail(String dayKey) async {
    final rows = await _db.rawQuery(
      '$_entrySelect WHERE f.$_focus AND f.local_day_key = ? '
      'ORDER BY f.completed_at_ms DESC',
      [dayKey],
    );
    return rows.map(_entry).toList();
  }

  static const _entrySelect =
      'SELECT f.id, f.session_type, f.outcome, f.planned_duration_sec, '
      'f.actual_duration_sec, f.completed_at_ms, f.local_day_key, '
      'f.started_at_ms, f.cycle_start_ms, f.round_number, f.total_rounds, '
      't.name, t.color_hex '
      'FROM focus_sessions f LEFT JOIN tags t ON t.id = f.tag_id';

  static HistoryEntry _entry(Map<String, Object?> r) => HistoryEntry(
    id: r['id']! as String,
    sessionType: SessionType.values.byName(r['session_type']! as String),
    outcome: SessionOutcome.values.byName(r['outcome']! as String),
    tagName: r['name'] as String?,
    tagColorHex: r['color_hex'] as int?,
    durationSec: r['actual_duration_sec']! as int,
    plannedSec: r['planned_duration_sec']! as int,
    completedAtMs: r['completed_at_ms']! as int,
    localDayKey: r['local_day_key']! as String,
    startedAtMs: r['started_at_ms'] as int?,
    cycleStartMs: r['cycle_start_ms'] as int?,
    roundNumber: r['round_number'] as int?,
    totalRounds: r['total_rounds'] as int?,
  );

  Future<void> deleteSession(String id) =>
      _db.delete('focus_sessions', where: 'id = ?', whereArgs: [id]);

  /// Consecutive days with focus, ending today. A day without focus yet
  /// today does not break a streak that ran through yesterday.
  static int _streak(DateTime today, Set<String> activeDays) {
    var day = today;
    if (!activeDays.contains(FocusSessionRecord.formatDayKey(day))) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var streak = 0;
    while (activeDays.contains(FocusSessionRecord.formatDayKey(day))) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }
}
