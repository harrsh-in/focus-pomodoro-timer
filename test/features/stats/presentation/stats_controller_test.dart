import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/stats/domain/stats_models.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/fake_platform.dart';
import '../../../helpers/test_database.dart';

// Returns its first `load` result only after [gate] completes, so the result is stale by then.
class _GatedRepository extends StatsRepository {
  _GatedRepository(super.db, this.gate);

  final Completer<void> gate;

  // Completes once the first load has read the database.
  final loaded = Completer<void>();
  var _loads = 0;

  @override
  Future<StatsSummary> load(DateTime localNow) async {
    final summary = await super.load(localNow);
    if (_loads++ == 0) {
      loaded.complete();
      await gate.future;
    }
    return summary;
  }
}

void main() {
  late Database database;
  final now = DateTime(2026, 12, 13, 18);

  Future<void> addSession(int number) => insertSession(database, {
    'id': 's$number',
    'session_type': 'focus',
    'planned_duration_sec': 1500,
    'actual_duration_sec': 1500,
    'completed_at_ms': now.millisecondsSinceEpoch + number,
    'local_day_key': '2026-12-13',
  });

  setUp(() async => database = await openTestDatabase());
  tearDown(() => database.close());

  test(
    'an older refresh finishing late does not overwrite a newer one',
    () async {
      final gate = Completer<void>();
      final repository = _GatedRepository(database, gate);
      final controller = StatsController(
        repository,
        analytics: FakeAnalyticsService(),
        clock: () => now,
      );

      await addSession(1);
      final stale = controller.refresh();
      await repository.loaded.future;
      await addSession(2);
      await controller.refresh();
      expect(controller.summary?.todaySessions, 2);

      gate.complete();
      await stale;
      expect(controller.summary?.todaySessions, 2);
    },
  );
}
