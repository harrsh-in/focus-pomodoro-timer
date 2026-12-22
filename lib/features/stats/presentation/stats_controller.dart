import 'package:material_ui/material_ui.dart';

import '../../timer/domain/timer_models.dart';
import '../data/stats_repository.dart';
import '../domain/cycles.dart';

class StatsController extends ChangeNotifier {
  StatsController(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final StatsRepository _repository;
  final DateTime Function() _clock;

  StatsSummary? _summary;
  DateTime _loadedAt = DateTime.fromMillisecondsSinceEpoch(0);
  // Null follows today, so the panel moves on at midnight.
  DateTime? _pickedDay;
  List<HistoryEntry> _dayEntries = const [];
  List<HistoryDay> _historyDays = const [];
  List<String> _insights = const [];

  /// Null until the first load finishes.
  StatsSummary? get summary => _summary;

  /// Local time of the last load; "Today" headers are relative to it.
  DateTime get loadedAt => _loadedAt;

  /// The History list: the last 30 days, grouped into cycles.
  List<HistoryDay> get historyDays => _historyDays;

  /// A few sentences about the last 30 days; empty until there is data.
  List<String> get insights => _insights;

  /// The day shown in the heatmap's day panel.
  DateTime get selectedDay => _pickedDay ?? _dayOf(_loadedAt);

  /// Completed focus sessions of [selectedDay], newest first.
  List<HistoryEntry> get dayEntries => _dayEntries;

  static DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  Future<void> refresh() async {
    final now = _clock();
    final summary = await _repository.load(now);
    final day = _pickedDay ?? _dayOf(now);
    _dayEntries = await _repository.dayDetail(
      FocusSessionRecord.formatDayKey(day),
    );
    final cycles = groupCycles(summary.intervals);
    _historyDays = groupHistory(cycles, summary.intervals);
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
    final picked = _dayOf(day);
    _pickedDay = picked == _dayOf(_clock()) ? null : picked;
    _dayEntries = await _repository.dayDetail(
      FocusSessionRecord.formatDayKey(picked),
    );
    notifyListeners();
  }

  Future<void> deleteSession(String id) async {
    await _repository.deleteSession(id);
    await refresh();
  }
}
