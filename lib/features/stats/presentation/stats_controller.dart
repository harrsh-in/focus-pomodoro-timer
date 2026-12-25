import 'package:material_ui/material_ui.dart';

import '../../../core/domain/timer_models.dart';
import '../../../core/platform/analytics_service.dart';
import '../../../core/utils/date_only.dart';
import '../data/stats_repository.dart';
import '../domain/cycle.dart';
import '../domain/history_grouping.dart';
import '../domain/insights.dart';
import '../domain/stats_models.dart';

class StatsController extends ChangeNotifier {
  StatsController(
    this._repository, {
    required this._analytics,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final StatsRepository _repository;
  final AnalyticsService _analytics;
  final DateTime Function() _clock;

  int _refreshId = 0;
  int _selectId = 0;
  StatsSummary? _summary;
  DateTime _loadedAt = DateTime.fromMillisecondsSinceEpoch(0);
  // Null follows today, so the panel moves on at midnight.
  DateTime? _pickedDay;
  List<HistoryEntry> _dayEntries = const [];
  List<HistoryDay> _historyDays = const [];
  List<String> _insights = const [];

  // Null until the first load finishes.
  StatsSummary? get summary => _summary;

  // Local time of the last load; "Today" headers are relative to it.
  DateTime get loadedAt => _loadedAt;

  // The History list: cycles of the last 30 days, grouped by day.
  List<HistoryDay> get historyDays => _historyDays;

  // A few sentences about the last 30 days; empty until there is data.
  List<String> get insights => _insights;

  // The day shown in the heatmap's day panel.
  DateTime get selectedDay => _pickedDay ?? today;

  // Local midnight of the day of the last load.
  DateTime get today => dateOnly(_loadedAt);

  // Focus sessions of [selectedDay] that ran, newest first.
  List<HistoryEntry> get dayEntries => _dayEntries;

  Future<List<HistoryEntry>> _loadDay(DateTime day) =>
      _repository.dayDetail(FocusSessionRecord.formatDayKey(day));

  // Reloads everything. Several triggers can overlap (session saved, app resumed, tab opened), so only the newest call applies its result; an older one that finishes late must not overwrite newer data.
  Future<void> refresh() async {
    final id = ++_refreshId;
    final now = _clock();
    final summary = await _repository.load(now);
    // The picked day can change while loading: read it again until stable.
    DateTime day;
    List<HistoryEntry> dayEntries;
    do {
      day = _pickedDay ?? dateOnly(now);
      dayEntries = await _loadDay(day);
    } while (day != (_pickedDay ?? dateOnly(now)));
    if (id != _refreshId) return;
    _dayEntries = dayEntries;
    final cycles = groupCycles(summary.intervals);
    _historyDays = groupHistory(cycles);
    _insights = buildInsights(
      cycles: cycles,
      intervals: summary.intervals,
      dayTotals: summary.dayTotals,
      now: now,
    );
    _summary = summary;
    _loadedAt = now;
    notifyListeners();
  }

  Future<void> selectDay(DateTime day) async {
    final id = ++_selectId;
    final picked = dateOnly(day);
    _pickedDay = picked == dateOnly(_clock()) ? null : picked;
    final entries = await _loadDay(picked);
    if (id != _selectId) return;
    _dayEntries = entries;
    notifyListeners();
  }

  Future<void> deleteSession(String id) async {
    await _repository.deleteSession(id);
    _analytics.log('session_deleted');
    await refresh();
  }
}
