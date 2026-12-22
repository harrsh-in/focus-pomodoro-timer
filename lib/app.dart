import 'dart:async';

import 'package:flutter/services.dart';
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
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: settingsController.themeMode,
      builder: (context, themeMode, home) => MaterialApp(
        title: 'Pomodoro',
        // Some OEMs relaunch the activity on a system theme change even though
        // the manifest handles uiMode; restoration keeps UI state across it.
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

class _AppShellState extends State<AppShell> with RestorationMixin {
  static const _timerTab = 0;
  static const _statsTab = 1;

  final _tabIndex = RestorableInt(_timerTab);
  late final StreamSubscription<void> _recorded;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Stats are a snapshot: reload when a session is recorded or the app
    // returns (the day may have changed). The Timer tab shows today's total.
    _recorded = widget.timerController.sessionRecorded.listen(
      (_) => widget.statsController.refresh(),
    );
    _lifecycle = AppLifecycleListener(onResume: widget.statsController.refresh);
  }

  @override
  String get restorationId => 'app_shell';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_tabIndex, 'tab_index');
    if (_tabIndex.value == _statsTab) widget.statsController.refresh();
  }

  @override
  void dispose() {
    _recorded.cancel();
    _lifecycle.dispose();
    _tabIndex.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    // Stats are a snapshot; reload whenever the tab is opened.
    if (index == _statsTab) widget.statsController.refresh();
    setState(() => _tabIndex.value = index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(colors, Theme.of(context).brightness),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _tabIndex.value,
            children: [
              TimerScreen(
                controller: widget.timerController,
                statsController: widget.statsController,
                settingsController: widget.settingsController,
              ),
              // The goal comes from Settings, so follow it, not the tab rebuild.
              ListenableBuilder(
                listenable: widget.settingsController,
                builder: (context, _) => StatsScreen(
                  controller: widget.statsController,
                  dailyTarget: widget.settingsController.settings.dailyGoal,
                  onStartFocusing: () => _selectTab(_timerTab),
                ),
              ),
              SettingsScreen(controller: widget.settingsController),
            ],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.borderSubtle)),
          ),
          child: NavigationBar(
            selectedIndex: _tabIndex.value,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.timer_outlined),
                selectedIcon: Icon(Icons.timer),
                label: 'Timer',
              ),
              NavigationDestination(
                icon: Icon(Icons.insert_chart_outlined),
                selectedIcon: Icon(Icons.insert_chart),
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
      ),
    );
  }
}
