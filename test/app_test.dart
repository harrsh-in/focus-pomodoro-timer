import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/app.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/settings/presentation/settings_controller.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_platform.dart';

import 'helpers/test_app.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    final (db, controller) = await createTimerController(tester);
    addTearDown(() => tester.runAsync(db.close));
    addTearDown(controller.dispose);

    SharedPreferences.setMockInitialValues({});
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    await tester.pumpWidget(
      PomodoroApp(
        timerController: controller,
        statsController: StatsController(StatsRepository(db)),
        settingsController: SettingsController(
          SettingsRepository(prefs),
          FakeAudioService(),
        ),
      ),
    );
  }

  testWidgets('shows the three navigation tabs', (tester) async {
    await pumpApp(tester);
    expect(find.text('Timer'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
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
