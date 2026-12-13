import 'package:material_ui/material_ui.dart';

import '../data/stats_repository.dart';

class StatsController extends ChangeNotifier {
  StatsController(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final StatsRepository _repository;
  final DateTime Function() _clock;

  StatsSummary? _summary;
  DateTime _loadedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Null until the first load finishes.
  StatsSummary? get summary => _summary;

  /// Local time of the last load; "Today" headers are relative to it.
  DateTime get loadedAt => _loadedAt;

  Future<void> refresh() async {
    final now = _clock();
    final summary = await _repository.load(now);
    _summary = summary;
    _loadedAt = now;
    notifyListeners();
  }

  Future<void> deleteSession(String id) async {
    await _repository.deleteSession(id);
    await refresh();
  }
}
