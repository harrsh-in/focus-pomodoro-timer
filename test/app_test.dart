import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/app.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/settings/presentation/settings_controller.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_platform.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('shows the three navigation tabs', (tester) async {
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
    expect(find.text('Timer'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
