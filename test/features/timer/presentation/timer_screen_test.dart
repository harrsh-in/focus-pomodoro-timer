import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/core/theme/tag_palette.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/settings/presentation/settings_controller.dart';
import 'package:pomodoro/features/settings/presentation/widgets/sound_sheets.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:pomodoro/features/stats/presentation/widgets/goal_caption.dart';
import 'package:pomodoro/features/timer/presentation/timer_controller.dart';
import 'package:pomodoro/features/timer/presentation/timer_screen.dart';
import 'package:pomodoro/features/timer/presentation/widgets/circular_timer_ring.dart';
import 'package:pomodoro/features/timer/presentation/widgets/tag_selector_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show Database, DatabaseException;

import '../../../helpers/fake_platform.dart';
import '../../../helpers/present.dart';
import '../../../helpers/test_app.dart';
import '../../../helpers/test_database.dart';

void main() {
  late FakeAmbientService ambient;
  late SettingsController settings;
  late Database database;

  Future<SettingsController> makeSettings(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = present(
      await tester.runAsync(SharedPreferences.getInstance),
    );
    ambient = FakeAmbientService();
    return settings = SettingsController(
      SettingsRepository(preferences),
      FakeAudioService(),
      ambient,
      FakeNotificationService(),
      FakeAnalyticsService(),
    );
  }

  // [sessions] are rows already in the database.
  Future<TimerController> pumpScreen(
    WidgetTester tester, {
    ThemeData? theme,
    DateTime Function()? clock,
    List<Map<String, Object?>> sessions = const [],
  }) async {
    final (opened, controller) = await createTimerController(
      tester,
      clock: clock,
    );
    database = opened;
    addTearDown(() => tester.runAsync(database.close));
    addTearDown(controller.dispose);
    final stats = StatsController(
      StatsRepository(database),
      analytics: FakeAnalyticsService(),
      clock: clock,
    );
    await tester.runAsync(() async {
      for (final session in sessions) {
        await insertSession(database, session);
      }
      await stats.refresh();
    });
    final settings = await makeSettings(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TimerScreen(
              controller: controller,
              goalCaption: GoalCaption(
                stats: stats,
                goal: controller.settings.dailyGoal,
              ),
              onChooseSound: () => showAmbientSheet(context, settings),
            ),
          ),
        ),
      ),
    );
    return controller;
  }

  testWidgets('shows an idle focus timer', (tester) async {
    await pumpScreen(tester);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('ROUND 1 OF 4'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Deep Work'), findsOneWidget);
    expect(find.text('Today 0m of 1h 40m'), findsOneWidget);
  });

  testWidgets('state changes are spoken through a live region', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await pumpScreen(tester);

    await tester.runAsync(controller.startOrResume);
    await tester.pump();
    final node = tester.getSemantics(
      find.bySemanticsLabel('Focus timer started'),
    );
    expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);

    await tester.runAsync(controller.pause);
    await tester.pump();
    expect(find.bySemanticsLabel('Focus timer paused'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the tag pill is disabled while the timer runs', (tester) async {
    final controller = await pumpScreen(tester);
    TagSelectorPill pill() => tester.widget(find.byType(TagSelectorPill));
    expect(pill().onTap, isNotNull);

    await tester.runAsync(controller.startOrResume);
    await tester.pump();
    expect(pill().onTap, isNull);

    await tester.runAsync(controller.pause);
    await tester.pump();
    expect(pill().onTap, isNotNull);
  });

  testWidgets(
    'a tag change on a paused session saves it and readies a new one',
    (tester) async {
      var now = DateTime(2026, 12, 13, 9);
      final controller = await pumpScreen(tester, clock: () => now);
      await tester.runAsync(controller.startOrResume);
      now = now.add(const Duration(minutes: 10));
      await tester.runAsync(controller.pause);
      await tester.pump();

      await tester.tap(find.byType(TagSelectorPill));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coding'));
      await tester.pumpAndSettle();
      expect(find.text('Switch to Coding?'), findsOneWidget);
      expect(
        find.textContaining(
          'Your 10m session will be saved with Deep Work. A new session is ready with Coding.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Switch'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Switch to Coding?'), findsNothing);
      expect(find.text('Coding'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
    },
  );

  testWidgets('the goal caption says when the goal is met', (tester) async {
    final now = DateTime(2026, 12, 13, 18);
    await pumpScreen(
      tester,
      clock: () => now,
      sessions: [
        {
          'id': 's1',
          'planned_duration_sec': 6000,
          'actual_duration_sec': 6000,
          'completed_at_ms': now.millisecondsSinceEpoch,
        },
      ],
    );
    expect(find.text('Today 1h 40m of 1h 40m · Goal met'), findsOneWidget);
  });

  testWidgets('start toggles the primary button to pause', (tester) async {
    final controller = await pumpScreen(tester);
    await tester.tap(find.text('Start'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(controller.state.status, TimerStatus.running);
    expect(find.text('Pause'), findsOneWidget);
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }

  testWidgets('reset is disabled at the start of round 1', (tester) async {
    final controller = await pumpScreen(tester);
    expect(controller.canReset, isFalse);
    await tester.tap(find.bySemanticsLabel('Start over'));
    await tester.pumpAndSettle();
    expect(find.text('Start over?'), findsNothing);
  });

  testWidgets('reset clears a started timer without asking', (tester) async {
    final controller = await pumpScreen(tester);
    await controller.skip();
    await controller.skip();
    await controller.startOrResume();
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Reset interval'));
    await settle(tester);
    expect(find.text('Start over?'), findsNothing);
    expect(controller.state.status, TimerStatus.idle);
    expect(find.text('ROUND 2 OF 4'), findsOneWidget);
  });

  testWidgets('reset at 0 asks, then starts over from round 1', (tester) async {
    final controller = await pumpScreen(tester);
    await controller.skip();
    await controller.skip();
    await settle(tester);
    expect(find.text('ROUND 2 OF 4'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Start over'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('ROUND 2 OF 4'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Start over'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start over'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.text('ROUND 1 OF 4'), findsOneWidget);
    expect(controller.state.sessionType, SessionType.focus);
    expect(controller.canReset, isFalse);
  });

  testWidgets('breaks name the round that follows', (tester) async {
    final controller = await pumpScreen(tester);
    await controller.skip();
    await settle(tester);
    expect(find.text('NEXT: ROUND 2 OF 4'), findsOneWidget);

    for (var skips = 0; skips < 6; skips++) {
      await controller.skip();
    }
    await settle(tester);
    expect(controller.state.sessionType, SessionType.longBreak);
    expect(find.text('CYCLE DONE · NEXT: ROUND 1'), findsOneWidget);
  });

  testWidgets('skipping a started focus says what was saved', (tester) async {
    var now = DateTime(2026, 12, 13, 9);
    final controller = await pumpScreen(tester, clock: () => now);
    await controller.skip();
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Skip'));
    await settle(tester);
    // A skipped break says nothing.
    expect(find.textContaining('saved'), findsNothing);

    await tester.tap(find.text('Focus'));
    await settle(tester);
    await controller.startOrResume();
    now = now.add(const Duration(minutes: 18));
    await tester.tap(find.bySemanticsLabel('Skip'));
    await settle(tester);
    expect(find.text('Focus skipped · 18m saved'), findsOneWidget);
  });

  testWidgets('long-pressing a control shows its name', (tester) async {
    await pumpScreen(tester);
    for (final label in ['Start over', 'Skip', 'Start']) {
      await tester.longPress(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(find.text(label), findsNWidgets(label == 'Start' ? 2 : 1));
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
  });

  testWidgets('switching mode shows that interval', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Long Break'));
    await tester.pump();
    expect(find.text('15:00'), findsOneWidget);
  });

  testWidgets('tag sheet selects a preset tag', (tester) async {
    final controller = await pumpScreen(tester);
    await tester.tap(find.text('Deep Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coding'));
    await tester.pumpAndSettle();
    expect(controller.activeTag?.name, 'Coding');
  });

  testWidgets('the headphones button picks a focus sound', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = await pumpScreen(tester);
    expect(find.bySemanticsLabel('Focus sound: None. Change'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Focus sound: None. Change'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pauses other audio.'), findsOneWidget);
    await tester.tap(find.text('Rain'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(settings.settings.ambientId, 'rain');
    expect(ambient.previews, ['rain']);

    // Close the sheet by tapping outside it.
    await tester.tapAt(const Offset(10, 10));
    await controller.updateSettings(settings.settings);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Focus sound: Rain. Change'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Manage Tags renames and deletes tags', (tester) async {
    final controller = await pumpScreen(tester);
    await tester.tap(find.text('Deep Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage Tags'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit Deep Work'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Writing');
    await tester.tap(find.text('Save'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(controller.activeTag?.name, 'Writing');
    expect(find.text('Writing'), findsWidgets);

    // Deleting the active tag moves the pill to the next tag.
    await tester.tap(find.byTooltip('Delete Writing'));
    await tester.pumpAndSettle();
    expect(find.text('Delete tag "Writing"?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(controller.activeTag?.name, 'Coding');
  });

  Future<void> openNewTag(WidgetTester tester) async {
    await tester.tap(find.byType(TagSelectorPill));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Tag'));
    await tester.pumpAndSettle();
  }

  testWidgets('New Tag checks the name, then selects the tag', (tester) async {
    final controller = await pumpScreen(tester);
    await openNewTag(tester);
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'coding');
    await tester.pump();
    expect(find.text('Enter a name'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.text('A tag with this name already exists'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Reviews');
    await tester.tap(find.bySemanticsLabel(TagPalette.choices.last.name));
    await tester.pump();
    await tester.tap(find.text('Create'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(controller.activeTag?.name, 'Reviews');
    expect(controller.activeTag?.colorHex, TagPalette.choices.last.hex);
  });

  testWidgets('a cancelled New Tag changes nothing', (tester) async {
    final controller = await pumpScreen(tester);
    await openNewTag(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(controller.activeTag?.name, 'Deep Work');
    expect(controller.tags, hasLength(4));
  });

  testWidgets('a failed save keeps the dialog usable', (tester) async {
    await pumpScreen(tester);
    await openNewTag(tester);
    await tester.enterText(find.byType(TextField), 'Reviews');
    await tester.runAsync(database.close);
    TextButton create() =>
        tester.widget(find.widgetWithText(TextButton, 'Create'));
    final errors = <Object>[];
    // Called here and not tapped, so the error it lets through can be caught.
    runZonedGuarded(
      () => create().onPressed?.call(),
      (error, _) => errors.add(error),
    );
    await settle(tester);
    expect(errors.single, isA<DatabaseException>());
    expect(create().onPressed, isNotNull);
  });

  testWidgets('tag sheet clears the tag with No tag', (tester) async {
    final controller = await pumpScreen(tester);
    await tester.tap(find.text('Deep Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No tag'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(controller.activeTag, isNull);
    expect(find.text('No tag'), findsOneWidget);
  });

  // Small, common and large phones; font scales up to Android's 2.0 max.
  const screens = [
    Size(320, 568),
    Size(360, 640),
    Size(360, 780),
    Size(412, 915),
  ];
  const textScales = [1.0, 1.35, 2.0];
  for (final screen in screens) {
    for (final textScale in textScales) {
      testWidgets(
        'fits ${screen.width.toInt()}x${screen.height.toInt()} at ${textScale}x text',
        (tester) async {
          tester.view.physicalSize = screen * 3;
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await pumpScreen(tester);
          expect(tester.takeException(), isNull);

          final ring = tester.getSize(find.byType(CircularTimerRing));
          expect(ring.width, lessThanOrEqualTo(screen.width - 40));
          expect(
            ring.width,
            inInclusiveRange(
              CircularTimerRing.minSize,
              CircularTimerRing.maxSize,
            ),
          );
          expect(find.text('Short Break'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('a typical phone gets the largest ring', (tester) async {
    tester.view.physicalSize = const Size(360, 780) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpScreen(tester);
    expect(
      tester.getSize(find.byType(CircularTimerRing)).width,
      CircularTimerRing.maxSize,
    );
  });

  for (final (label, theme) in [
    ('dark', AppTheme.dark),
    ('light', AppTheme.light),
  ]) {
    testWidgets('meets tap target, label and contrast guidelines ($label)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, theme: theme);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(find.bySemanticsLabel('Start over'), findsOneWidget);
      expect(find.bySemanticsLabel('Skip'), findsOneWidget);
      handle.dispose();
    });
  }
}
