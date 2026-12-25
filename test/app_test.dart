import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/app.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/core/theme/app_motion.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/settings/presentation/settings_controller.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:pomodoro/features/timer/presentation/timer_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_channels.dart';
import 'helpers/fake_platform.dart';
import 'helpers/present.dart';
import 'helpers/test_app.dart';

void main() {
  late FakeAnalyticsService analytics;

  // [shared] is the saved answer to the first-launch question; null means the user has not been asked yet.
  Future<(TimerController, StatsController)> pumpApp(
    WidgetTester tester, {
    DateTime Function()? clock,
    bool? shared = false,
    Map<String, Object> older = const {},
  }) async {
    final (database, controller) = await createTimerController(
      tester,
      clock: clock,
    );
    addTearDown(() => tester.runAsync(database.close));
    addTearDown(controller.dispose);

    SharedPreferences.setMockInitialValues({
      'settings.share_usage_posthog': ?shared,
      ...older,
    });
    final preferences = present(
      await tester.runAsync(SharedPreferences.getInstance),
    );
    final stats = StatsController(StatsRepository(database), clock: clock);
    analytics = FakeAnalyticsService();
    await tester.pumpWidget(
      PomodoroApp(
        timerController: controller,
        statsController: stats,
        settingsController: SettingsController(
          SettingsRepository(preferences),
          FakeAudioService(),
          FakeAmbientService(),
          FakeNotificationService(),
          analytics,
        ),
        analytics: analytics,
      ),
    );
    return (controller, stats);
  }

  testWidgets('shows the three navigation tabs', (tester) async {
    await pumpApp(tester);
    expect(find.text('Timer'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('a tab icon fades to its selected icon', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(AppMotion.fade);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
  });

  testWidgets('first launch asks before sharing; Share turns it on', (
    tester,
  ) async {
    await pumpApp(tester, shared: null);
    await tester.pumpAndSettle();
    expect(find.text('Share usage data?'), findsOneWidget);

    final opened = recordCalls('plugins.flutter.io/url_launcher', (_) => true);
    await tester.tap(find.text('Privacy Policy'));
    expect(
      opened.single.arguments,
      containsPair('url', endsWith('/privacy-policy')),
    );

    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(analytics.enabled, isTrue);
    expect(analytics.events, [
      'screen timer',
      'usage_sharing_enabled',
      'screen timer',
    ]);
  });

  testWidgets('first launch: No thanks keeps sharing off', (tester) async {
    await pumpApp(tester, shared: null);
    await tester.pumpAndSettle();

    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    expect(analytics.enabled, isFalse);
    expect(analytics.events, ['screen timer']);
  });

  testWidgets('a yes given for Firebase is asked again', (tester) async {
    await pumpApp(tester, shared: null, older: {'settings.share_usage': true});
    await tester.pumpAndSettle();
    expect(find.text('Share usage data?'), findsOneWidget);
  });

  testWidgets('an answered question is not asked again', (tester) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('follows the system light/dark setting', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await pumpApp(tester);
    Color canvas() =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor ??
        Theme.of(tester.element(find.byType(Scaffold).first))
            .scaffoldBackgroundColor;
    expect(canvas(), AppColors.light.bgCanvas);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(canvas(), AppColors.dark.bgCanvas);
  });

  testWidgets('Stats reloads when a session is recorded while open', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 13, 9);
    final (controller, stats) = await pumpApp(tester, clock: () => now);
    Future<void> realDelay(int milliseconds) => tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );

    await tester.tap(find.text('Stats'));
    await realDelay(50);
    expect(stats.summary?.todaySessions, 0);

    // The ticker is created in the real zone, so it fires during realDelay.
    await tester.runAsync(controller.startOrResume);
    now = now.add(const Duration(minutes: 26));
    await realDelay(600);
    // The shell's listener runs in the test zone: flush it, then let the reload finish.
    await tester.pump();
    await realDelay(50);
    expect(stats.summary?.todaySessions, 1);
  });

  testWidgets('Start focusing in an empty History opens the Timer tab', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Stats'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 0);
    expect(analytics.events, ['screen timer', 'screen stats', 'screen timer']);
  });

  testWidgets('the headphones button opens the focus sound sheet', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.headphones_outlined));
    await tester.pumpAndSettle();
    expect(find.text('BACKGROUND SOUND'), findsOneWidget);
  });

  testWidgets('a chosen theme overrides the system setting', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    // Tall enough that APPEARANCE, last in the lazy list, is built.
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('keeps the selected tab when the activity is recreated', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.restartAndRestore();
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 2);
  });
}
