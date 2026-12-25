import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/platform/analytics_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/confirm_dialog.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/settings/presentation/widgets/sound_sheets.dart';
import 'features/stats/presentation/stats_controller.dart';
import 'features/stats/presentation/stats_screen.dart';
import 'features/stats/presentation/widgets/goal_caption.dart';
import 'features/timer/presentation/timer_controller.dart';
import 'features/timer/presentation/timer_screen.dart';

// The three tabs. It wires the features together, so they do not import each other.
class AppShell extends StatefulWidget {
  const AppShell({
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
    // Stats are a snapshot: reload when a session is recorded or the app returns (the day may have changed). The Timer tab shows today's total.
    _recorded = widget.timerController.sessionRecorded.listen(
      (_) => widget.statsController.refresh(),
    );
    _lifecycle = AppLifecycleListener(onResume: widget.statsController.refresh);
    if (widget.settingsController.shareUsage.value == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askShareUsage());
    }
  }

  // First launch: nothing is sent until the user agrees. Closing the dialog counts as no. It is asked again only if the app is closed before an answer.
  Future<void> _askShareUsage() async {
    final share = await confirmDialog(
      context,
      title: 'Share anonymous usage data?',
      message: 'Help improve Pomodoro. It sends which features are used and crash reports. No personal data, no tag names, no account. You can change this anytime in Settings.',
      cancelLabel: 'No thanks',
      confirmLabel: 'Share',
    );
    await widget.settingsController.setShareUsage(share);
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
    if (index != _tabIndex.value) {
      widget.analytics.log('screen_view', {
        'screen_name': const ['timer', 'stats', 'settings'][index],
      });
    }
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
              // The goal comes from Settings, so both tabs follow it, not the tab rebuild.
              ListenableBuilder(
                listenable: widget.settingsController,
                builder: (context, _) => TimerScreen(
                  controller: widget.timerController,
                  goalCaption: GoalCaption(
                    stats: widget.statsController,
                    goal: widget.settingsController.settings.dailyGoal,
                  ),
                  onChooseSound: () =>
                      showAmbientSheet(context, widget.settingsController),
                ),
              ),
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
