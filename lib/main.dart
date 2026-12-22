import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/platform/ambient_service.dart';
import 'core/platform/audio_service.dart';
import 'core/platform/notification_service.dart';
import 'core/platform/wakelock_service.dart';
import 'features/stats/data/stats_repository.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/timer/data/tag_repository.dart';
import 'features/timer/data/timer_snapshot_repository.dart';
import 'features/timer/presentation/timer_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 15+ forces edge-to-edge; this gives older versions the same look.
  // Insets are handled by SafeArea and NavigationBar in app.dart.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final (db, prefs) = await (
    AppDatabase.open(),
    SharedPreferences.getInstance(),
  ).wait;
  final notifications = NotificationService(prefs);
  await notifications.init();

  final audio = AudioService();
  final ambient = AmbientService();
  final settingsController = SettingsController(
    SettingsRepository(prefs),
    audio,
    ambient,
    notifications,
  );

  final timerController = TimerController(
    snapshotRepository: TimerSnapshotRepository(db),
    tagRepository: TagRepository(db),
    notifications: notifications,
    audio: audio,
    ambient: ambient,
    wakelock: WakelockService(),
    settings: settingsController.settings,
  );
  await timerController.init();
  settingsController.addListener(
    () => timerController.updateSettings(settingsController.settings),
  );

  // The Timer tab shows today's total, so Stats load before the first frame.
  final statsController = StatsController(StatsRepository(db));
  await statsController.refresh();

  runApp(
    PomodoroApp(
      timerController: timerController,
      statsController: statsController,
      settingsController: settingsController,
    ),
  );
}
