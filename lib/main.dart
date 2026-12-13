import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/platform/audio_service.dart';
import 'core/platform/notification_service.dart';
import 'core/platform/wakelock_service.dart';
import 'core/theme/app_colors.dart';
import 'features/stats/data/stats_repository.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/timer/data/tag_repository.dart';
import 'features/timer/data/timer_snapshot_repository.dart';
import 'features/timer/presentation/timer_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgCanvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final db = await AppDatabase.open();
  final prefs = await SharedPreferences.getInstance();
  final notifications = NotificationService(prefs);
  await notifications.init();

  final timerController = TimerController(
    snapshotRepository: TimerSnapshotRepository(db),
    tagRepository: TagRepository(db),
    notifications: notifications,
    audio: AudioService(),
    wakelock: WakelockService(),
  );
  await timerController.init();

  runApp(
    PomodoroApp(
      timerController: timerController,
      statsController: StatsController(StatsRepository(db)),
    ),
  );
}
