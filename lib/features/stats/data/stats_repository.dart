import 'package:sqflite/sqflite.dart';

import '../../../core/domain/timer_models.dart';
import '../../../core/utils/date_only.dart';
import '../domain/stats_models.dart';

// Read model over focus time. Breaks and intervals with no time run are excluded from every total.
class StatsRepository {
  const StatsRepository(this._database);

  final Database _database;

  static const historyDays = 30;

  // Every total, streak and list in the app must use this filter: the table also holds breaks and intervals that never ran. Time run counts whether the interval finished, was stopped or was skipped: the user worked it.
  static const _focus = "session_type = 'focus' AND actual_duration_sec > 0";

  Future<StatsSummary> load(DateTime localNow) async {
    final today = dateOnly(localNow);
    final todayKey = FocusSessionRecord.formatDayKey(today);
    final weekDays = [
      for (var daysAgo = 6; daysAgo >= 0; daysAgo--)
        DateTime(today.year, today.month, today.day - daysAgo),
    ];

    final dayRows = await _database.rawQuery(
      'SELECT local_day_key, SUM(actual_duration_sec) AS sec, COUNT(*) AS sessions FROM focus_sessions WHERE $_focus GROUP BY local_day_key',
    );
    final dayTotals = {
      for (final row in dayRows)
        row['local_day_key'] as String: (
          sec: row['sec'] as int,
          sessions: row['sessions'] as int,
        ),
    };
    final secByDay = {
      for (final MapEntry(:key, :value) in dayTotals.entries) key: value.sec,
    };

    final tagRows = await _database.rawQuery(
      'SELECT f.tag_id, t.name, t.color_hex, SUM(f.actual_duration_sec) AS sec FROM focus_sessions f LEFT JOIN tags t ON t.id = f.tag_id WHERE f.$_focus AND f.local_day_key >= ? GROUP BY f.tag_id ORDER BY sec DESC',
      [FocusSessionRecord.formatDayKey(weekDays.first)],
    );

    // The one query without the _focus filter: History lists breaks and intervals with no time too. Nothing here may feed a total. Whole cycles only: one that began before the window is left out, not cut.
    final since = DateTime(
      today.year,
      today.month,
      today.day - historyDays + 1,
    );
    final historyRows = await _database.rawQuery(
      '$_entrySelect WHERE f.cycle_start_ms >= ? ORDER BY f.completed_at_ms DESC',
      [since.millisecondsSinceEpoch],
    );

    return StatsSummary(
      todayFocusSec: secByDay[todayKey] ?? 0,
      todaySessions: dayTotals[todayKey]?.sessions ?? 0,
      streakDays: _streak(today, secByDay.keys.toSet()),
      lastSevenDays: [
        for (final day in weekDays)
          DayTotal(
            day: day,
            focusSec: secByDay[FocusSessionRecord.formatDayKey(day)] ?? 0,
          ),
      ],
      tagBreakdown: [
        for (final row in tagRows)
          TagTotal(
            tagId: row['tag_id'] as String?,
            name: (row['name'] as String?) ?? 'No tag',
            colorHex: row['color_hex'] as int?,
            focusSec: row['sec'] as int,
          ),
      ],
      intervals: historyRows.map(_entry).toList(),
      dayTotals: dayTotals,
    );
  }

  // One day's focus sessions that ran, newest first.
  Future<List<HistoryEntry>> dayDetail(String dayKey) async {
    final rows = await _database.rawQuery(
      '$_entrySelect WHERE f.$_focus AND f.local_day_key = ? ORDER BY f.completed_at_ms DESC',
      [dayKey],
    );
    return rows.map(_entry).toList();
  }

  static const _entrySelect =
      'SELECT f.id, f.session_type, f.outcome, f.planned_duration_sec, f.actual_duration_sec, f.completed_at_ms, f.local_day_key, f.started_at_ms, f.cycle_start_ms, f.round_number, f.total_rounds, t.name, t.color_hex FROM focus_sessions f LEFT JOIN tags t ON t.id = f.tag_id';

  static HistoryEntry _entry(Map<String, Object?> row) => HistoryEntry(
    id: row['id'] as String,
    sessionType: SessionType.values.byName(row['session_type'] as String),
    outcome: SessionOutcome.values.byName(row['outcome'] as String),
    tagName: row['name'] as String?,
    tagColorHex: row['color_hex'] as int?,
    durationSec: row['actual_duration_sec'] as int,
    plannedSec: row['planned_duration_sec'] as int,
    completedAtMs: row['completed_at_ms'] as int,
    localDayKey: row['local_day_key'] as String,
    startedAtMs: row['started_at_ms'] as int?,
    cycleStartMs: row['cycle_start_ms'] as int,
    roundNumber: row['round_number'] as int,
    totalRounds: row['total_rounds'] as int,
  );

  Future<void> deleteSession(String id) =>
      _database.delete('focus_sessions', where: 'id = ?', whereArgs: [id]);

  // Consecutive days with focus, ending today. A day without focus yet today does not break a streak that ran through yesterday.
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
