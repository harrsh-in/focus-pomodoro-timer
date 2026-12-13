import 'package:material_ui/material_ui.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/stats/presentation/stats_screen.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/timer/presentation/timer_controller.dart';
import 'features/timer/presentation/timer_screen.dart';

class PomodoroApp extends StatelessWidget {
  const PomodoroApp({
    super.key,
    required this.timerController,
    required this.statsController,
    required this.settingsController,
  });

  final TimerController timerController;
  final StatsController statsController;
  final SettingsController settingsController;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pomodoro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: AppShell(
        timerController: timerController,
        statsController: statsController,
        settingsController: settingsController,
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.timerController,
    required this.statsController,
    required this.settingsController,
  });

  final TimerController timerController;
  final StatsController statsController;
  final SettingsController settingsController;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _statsTab = 1;

  int _tabIndex = 0;

  void _selectTab(int index) {
    // Stats are a snapshot; reload whenever the tab is opened.
    if (index == _statsTab) widget.statsController.refresh();
    setState(() => _tabIndex = index);
  }

  /// One full cycle of focus rounds.
  Duration get _dailyTarget {
    final settings = widget.timerController.settings;
    return settings.focusDuration * settings.roundsBeforeLongBreak;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tabIndex,
          children: [
            TimerScreen(controller: widget.timerController),
            StatsScreen(
              controller: widget.statsController,
              dailyTarget: _dailyTarget,
            ),
            SettingsScreen(controller: widget.settingsController),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer),
              label: 'Timer',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Stats',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
