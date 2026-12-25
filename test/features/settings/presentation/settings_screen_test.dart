import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/settings/presentation/settings_controller.dart';
import 'package:pomodoro/features/settings/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_channels.dart';
import '../../../helpers/fake_platform.dart';
import '../../../helpers/present.dart';

void main() {
  late FakeAudioService audio;
  late FakeAmbientService ambient;
  late FakeNotificationService notifications;
  late FakeAnalyticsService analytics;

  Future<SettingsController> pumpSettings(
    WidgetTester tester, {
    ThemeData? theme,
    bool alertsOnTime = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = present(
      await tester.runAsync(SharedPreferences.getInstance),
    );
    audio = FakeAudioService();
    ambient = FakeAmbientService();
    notifications = FakeNotificationService()..alertsOnTime = alertsOnTime;
    analytics = FakeAnalyticsService();
    final controller = SettingsController(
      SettingsRepository(preferences),
      audio,
      ambient,
      notifications,
      analytics,
    );
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(body: SettingsScreen(controller: controller)),
      ),
    );
    return controller;
  }

  testWidgets('Alerts on Time shows only while exact alarms are off', (
    tester,
  ) async {
    await pumpSettings(tester);
    expect(find.text('Alerts on Time'), findsNothing);

    await pumpSettings(tester, alertsOnTime: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alerts on Time'));
    expect(notifications.allowAlertsRequests, 1);
  });

  testWidgets('sharing usage data is off until chosen, and can be changed', (
    tester,
  ) async {
    final controller = await pumpSettings(tester);
    expect(controller.shareUsage.value, isNull);

    await tester.tap(find.text('Share Usage Data'));
    await tester.pump();
    expect(controller.shareUsage.value, isTrue);
    expect(analytics.enabled, isTrue);

    await tester.tap(find.text('Share Usage Data'));
    await tester.pump();
    expect(controller.shareUsage.value, isFalse);
    expect(analytics.enabled, isFalse);
  });

  testWidgets('the privacy policy opens in the browser', (tester) async {
    final calls = recordCalls('plugins.flutter.io/url_launcher', (_) => true);
    await pumpSettings(tester);
    await tester.tap(find.text('Privacy policy'));
    await tester.pump();
    expect(
      calls.single.arguments,
      containsPair('url', endsWith('/privacy-policy')),
    );
  });

  testWidgets('a changed setting logs its name and value only', (tester) async {
    await pumpSettings(tester);
    await tester.tap(find.byTooltip('Increase Focus Duration'));
    await tester.pump();
    expect(analytics.events, [
      'setting_changed {name: focus_minutes, value: 30}',
    ]);
  });

  testWidgets('steppers change durations within range', (tester) async {
    final controller = await pumpSettings(tester);
    expect(find.text('25m'), findsOneWidget);

    await tester.tap(find.byTooltip('Increase Focus Duration'));
    await tester.pump();
    expect(controller.settings.focusDuration, const Duration(minutes: 30));
    expect(find.text('30m'), findsOneWidget);

    for (var taps = 0; taps < 10; taps++) {
      await tester.tap(find.byTooltip('Decrease Short Break'));
      await tester.pump();
    }
    expect(controller.settings.shortBreakDuration, const Duration(minutes: 1));
    final decrease = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.remove).at(1),
    );
    expect(decrease.onPressed, isNull);
  });

  testWidgets('choosing a focus sound previews it and shows its volume', (
    tester,
  ) async {
    final controller = await pumpSettings(tester);
    expect(find.text('Sound Volume'), findsNothing);

    await tester.tap(find.text('Background Sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rain'));
    await tester.pumpAndSettle();
    expect(controller.settings.ambientId, 'rain');
    expect(ambient.previews, ['rain']);

    // Close the sheet by tapping outside it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    await tester.tap(find.byTooltip('Increase Sound Volume'));
    await tester.pump();
    expect(controller.settings.ambientVolume, 60);
  });

  testWidgets('daily goal starts at one cycle and steps by 15 minutes', (
    tester,
  ) async {
    final controller = await pumpSettings(tester);
    expect(find.text('1h 40m'), findsOneWidget);

    await tester.tap(find.byTooltip('Increase Daily Goal'));
    await tester.pump();
    expect(controller.settings.dailyGoalMinutes, 115);
    expect(find.text('1h 55m'), findsOneWidget);
  });

  testWidgets('switches toggle settings', (tester) async {
    final controller = await pumpSettings(tester);
    await tester.tap(find.text('Auto-start Breaks'));
    await tester.pump();
    expect(controller.settings.autoStartBreaks, isTrue);

    await tester.tap(find.text('Keep Screen Awake'));
    await tester.pump();
    expect(controller.settings.keepScreenAwake, isFalse);

    await tester.tap(find.text('Auto-start Focus'));
    await tester.pump();
    await tester.tap(find.text('Haptic Feedback'));
    await tester.pump();
    expect(controller.settings.autoStartFocus, isTrue);
    expect(controller.settings.hapticsEnabled, isFalse);
  });

  testWidgets('choosing a chime selects and previews it', (tester) async {
    final controller = await pumpSettings(tester);
    await tester.tap(find.text('Completion Chime'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Woodblock'));
    await tester.pumpAndSettle();
    expect(controller.settings.chimeId, 'woodblock');
    expect(audio.played, ['woodblock']);
  });

  testWidgets('theme control saves the choice and reports selection', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final controller = await pumpSettings(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('System theme')),
      matchesSemantics(
        label: 'System theme',
        isButton: true,
        isSelected: true,
        isEnabled: true,
        hasEnabledState: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );

    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(controller.themeMode.value, ThemeMode.dark);
    expect(find.text('Changes apply from the next interval.'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('steppers are adjustable for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await pumpSettings(tester);
    final node = tester.getSemantics(find.bySemanticsLabel('Rounds per Cycle'));
    expect(node.value, '4 rounds');
    tester.semantics.increase(find.semantics.byLabel('Rounds per Cycle'));
    await tester.pump();
    expect(controller.settings.roundsBeforeLongBreak, 5);
    tester.semantics.decrease(find.semantics.byLabel('Long Break'));
    await tester.pump();
    expect(controller.settings.longBreakDuration, const Duration(minutes: 10));
    handle.dispose();
  });

  for (final (label, theme) in [
    ('dark', AppTheme.dark),
    ('light', AppTheme.light),
  ]) {
    testWidgets('meets tap target, label and contrast guidelines ($label)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSettings(tester, theme: theme);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
