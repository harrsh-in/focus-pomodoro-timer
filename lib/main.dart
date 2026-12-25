import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show Database;

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/platform/ambient_service.dart';
import 'core/platform/analytics_service.dart';
import 'core/platform/audio_service.dart';
import 'core/platform/notification_service.dart';
import 'core/platform/timer_widget_service.dart';
import 'core/platform/wakelock_service.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/stats/data/stats_repository.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/timer/data/tag_repository.dart';
import 'features/timer/data/timer_snapshot_repository.dart';
import 'features/timer/presentation/timer_controller.dart';

// Builds the settings and the timer, for the app and for a headless run.
Future<(Database, SettingsController, TimerController, AnalyticsService)>
_setUp(TimerWidgetService widget, {bool headless = false}) async {
  final (database, preferences) = await (
    AppDatabase.open(),
    SharedPreferences.getInstance(),
  ).wait;
  final notifications = NotificationService(preferences);
  await notifications.init();

  final settingsRepository = SettingsRepository(preferences);
  final analytics = AnalyticsService();
  await analytics.init(enabled: settingsRepository.loadShareUsage() ?? false);

  final audio = AudioService();
  final ambient = AmbientService();
  final settingsController = SettingsController(
    settingsRepository,
    audio,
    ambient,
    notifications,
    analytics,
  );

  final timerController = TimerController(
    snapshotRepository: TimerSnapshotRepository(database),
    tagRepository: TagRepository(database),
    notifications: notifications,
    audio: audio,
    ambient: ambient,
    wakelock: WakelockService(),
    widget: widget,
    analytics: analytics,
    settings: settingsController.settings,
  );
  await timerController.init(headless: headless);
  settingsController.addListener(
    () => timerController.updateSettings(settingsController.settings),
  );
  return (database, settingsController, timerController, analytics);
}

// Entry point of the engine the native side starts, with no screen, when a widget or notification button is tapped while the app is not running (TimerActions.kt). [args] holds the action and the tap time in epoch ms.
@pragma('vm:entry-point')
Future<void> timerAction(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final widget = TimerWidgetService();
  final (_, _, timerController, analytics) = await _setUp(
    widget,
    headless: true,
  );
  final handled = await timerController.handleAction(
    args.first,
    atMs: int.parse(args.last),
  );
  await analytics.flush();
  await widget.done(handled: handled);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 15+ forces edge-to-edge; this gives older versions the same look. Insets are handled by SafeArea and NavigationBar in app.dart.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final widget = TimerWidgetService();
  final (database, settingsController, timerController, analytics) =
      await _setUp(widget);
  widget.onAction(
    (action, atMs) => timerController.handleAction(action, atMs: atMs),
  );
  void sendTheme() =>
      unawaited(widget.setTheme(settingsController.themeMode.value.name));
  sendTheme();
  settingsController.themeMode.addListener(sendTheme);

  // The Timer tab shows today's total, so Stats load before the first frame.
  final statsController = StatsController(
    StatsRepository(database),
    analytics: analytics,
  );
  await statsController.refresh();

  runApp(
    PomodoroApp(
      timerController: timerController,
      statsController: statsController,
      settingsController: settingsController,
      analytics: analytics,
    ),
  );
}
