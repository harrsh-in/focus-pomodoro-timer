import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:pomodoro/features/timer/data/timer_snapshot_repository.dart';
import 'package:pomodoro/features/timer/presentation/timer_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_platform.dart';
import 'present.dart';
import 'test_database.dart';

// Opens an in-memory database and an initialized [TimerController]. Real async work must run outside the widget test's fake async zone.
Future<(Database, TimerController)> createTimerController(
  WidgetTester tester, {
  DateTime Function()? clock,
}) async {
  return present(
    await tester.runAsync(() async {
      final database = await openTestDatabase();
      final controller = TimerController(
        snapshotRepository: TimerSnapshotRepository(database),
        tagRepository: TagRepository(database),
        notifications: FakeNotificationService(),
        audio: FakeAudioService(),
        ambient: FakeAmbientService(),
        wakelock: FakeWakelockService(),
        widget: FakeTimerWidgetService(),
        analytics: FakeAnalyticsService(),
        clock: clock,
      );
      await controller.init();
      return (database, controller);
    }),
  );
}
