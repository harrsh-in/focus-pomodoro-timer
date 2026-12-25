import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/platform/analytics_service.dart';
import 'core/platform/haptics.dart';
import 'core/platform/privacy_policy.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/confirm_dialog.dart';
import 'core/widgets/fade_on_change.dart';
import 'core/widgets/tab_destination.dart';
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
  static const _tabs = [
    (label: 'Timer', icon: Icons.timer_outlined, selectedIcon: Icons.timer),
    (
      label: 'Stats',
      icon: Icons.insert_chart_outlined,
      selectedIcon: Icons.insert_chart,
    ),
    (
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
    ),
  ];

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

  // Nothing is sent until the user agrees. Closing the dialog counts as no. It is asked again only if the app is closed before an answer.
  Future<void> _askShareUsage() async {
    final share = await confirmDialog(
      context,
      title: 'Share usage data?',
      message: 'It helps fix bugs and improve Pomodoro. The app sends feature use, session lengths, crash reports, phone details, your country and city, and a random ID to PostHog, stored in the EU. Never your name or tag names. You can change this anytime in Settings.',
      cancelLabel: 'No thanks',
      confirmLabel: 'Share',
      link: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.of(context).textPrimary,
          minimumSize: const Size(0, AppTheme.minTouchTarget),
          padding: EdgeInsets.zero,
          textStyle: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(decoration: TextDecoration.underline),
        ),
        onPressed: withHaptic(openPrivacyPolicy),
        child: const Text('Privacy Policy'),
      ),
    );
    await widget.settingsController.setShareUsage(share);
    // The one at launch was dropped: sharing was not on yet.
    if (share && mounted) _logScreen();
  }

  @override
  String get restorationId => 'app_shell';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_tabIndex, 'tab_index');
    if (initialRestore) _logScreen();
    if (_tabIndex.value == _statsTab) widget.statsController.refresh();
  }

  @override
  void dispose() {
    _recorded.cancel();
    _lifecycle.dispose();
    _tabIndex.dispose();
    super.dispose();
  }

  void _logScreen() => widget.analytics.logScreen(
    const ['timer', 'stats', 'settings'][_tabIndex.value],
  );

  void _selectTab(int index) {
    final hasChanged = index != _tabIndex.value;
    // Stats are a snapshot; reload whenever the tab is opened.
    if (index == _statsTab) widget.statsController.refresh();
    setState(() => _tabIndex.value = index);
    if (hasChanged) _logScreen();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(colors, Theme.of(context).brightness),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: FadeOnChange(
            value: _tabIndex.value,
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
        ),
        bottomNavigationBar: DecoratedBox(
          // Also colours the gesture area under the bar.
          decoration: BoxDecoration(
            color: colors.bgSurface,
            border: Border(top: BorderSide(color: colors.borderSubtle)),
          ),
          child: NavigationBar(
            selectedIndex: _tabIndex.value,
            animationDuration: Duration.zero,
            onDestinationSelected: (index) {
              haptic();
              _selectTab(index);
            },
            destinations: [
              for (final (index, tab) in _tabs.indexed)
                TabDestination(
                  icon: tab.icon,
                  selectedIcon: tab.selectedIcon,
                  label: tab.label,
                  selected: index == _tabIndex.value,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
