import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';
import 'core/platform/analytics_service.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/timer/presentation/timer_controller.dart';

class PomodoroApp extends StatelessWidget {
  const PomodoroApp({
    super.key,
    required this.timerController,
    required this.statsController,
    required this.settingsController,
    required this.analytics,
  });

  final TimerController timerController;
  final StatsController statsController;
  final SettingsController settingsController;
  final AnalyticsService analytics;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: settingsController.themeMode,
      builder: (context, themeMode, home) => MaterialApp(
        title: 'Pomodoro',
        // Some OEMs relaunch the activity on a system theme change even though the manifest handles uiMode; restoration keeps UI state across it.
        restorationScopeId: 'app',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: home,
      ),
      child: AppShell(
        timerController: timerController,
        statsController: statsController,
        settingsController: settingsController,
        analytics: analytics,
      ),
    );
  }
}
