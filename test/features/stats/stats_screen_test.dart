import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/timer/domain/timer_models.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:pomodoro/features/stats/presentation/stats_screen.dart';

import '../../helpers/test_database.dart';

void main() {
  final now = DateTime(2026, 12, 13, 18);
  var startFocusingTaps = 0;

  setUp(() => startFocusingTaps = 0);

  Future<StatsController> pumpStats(
    WidgetTester tester, {
    bool withSession = true,
    int? startedAtMs,
    DateTime? sessionDay,
    DateTime? today,
    ThemeData? theme,
  }) async {
    final (db, controller) = (await tester.runAsync(() async {
      final db = await openTestDatabase();
      if (withSession) {
        final day = sessionDay ?? now;
        final end = DateTime(day.year, day.month, day.day, 9, 25);
        await db.insert('focus_sessions', {
          'id': 's1',
          'tag_id': 'coding',
          'session_type': 'focus',
          'planned_duration_sec': 1500,
          'actual_duration_sec': 1500,
          'completed_at_ms': end.millisecondsSinceEpoch,
          'started_at_ms': startedAtMs,
          'local_day_key': FocusSessionRecord.formatDayKey(day),
        });
      }
      final controller = StatsController(
        StatsRepository(db),
        clock: () => today ?? now,
      );
      await controller.refresh();
      return (db, controller);
    }))!;
    addTearDown(() => tester.runAsync(db.close));
    // Tall enough that the lazily built history list is on screen.
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: StatsScreen(
            controller: controller,
            dailyTarget: const Duration(minutes: 100),
            onStartFocusing: () => startFocusingTaps++,
          ),
        ),
      ),
    );
    return controller;
  }

  testWidgets('shows KPIs, chart, tag breakdown and history', (tester) async {
    await pumpStats(tester);
    expect(find.text('25m'), findsWidgets);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('1d'), findsOneWidget);
    expect(find.text('Target 1h 40m'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    final segment = find.descendant(
      of: find.byType(ClipRRect),
      matching: find.byType(ColoredBox),
    );
    expect(tester.getSize(segment.first).height, 8);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Coding'), findsWidgets);
    // An old row has no stored start, so it is estimated and marked.
    expect(find.text('~9:00 AM – 9:25 AM'), findsWidgets);
  });

  testWidgets('shows the stored start time after a pause', (tester) async {
    // Paused for 10 minutes: 8:45 start, 9:25 end, 25m of focus.
    await pumpStats(
      tester,
      startedAtMs: DateTime(2026, 12, 13, 8, 45).millisecondsSinceEpoch,
    );
    expect(find.text('8:45 AM – 9:25 AM'), findsWidgets);
  });

  testWidgets('day panel steps one day at a time across a month', (
    tester,
  ) async {
    await pumpStats(
      tester,
      sessionDay: DateTime(2026, 11, 30),
      today: DateTime(2026, 12, 2, 18),
    );
    Future<void> step(String tooltip) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    expect(find.text('Today · No focus'), findsOneWidget);
    await step('Previous day');
    expect(find.text('Yesterday · No focus'), findsOneWidget);
    await step('Previous day');
    expect(find.text('Mon, Nov 30 · 25m · 1 session'), findsOneWidget);
    // The day's sessions are listed, and nothing exists before the first.
    expect(find.text('~9:00 AM – 9:25 AM'), findsWidgets);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left),
          )
          .onPressed,
      isNull,
    );
    await step('Next day');
    expect(find.text('Yesterday · No focus'), findsOneWidget);
  });

  testWidgets('empty state offers a way to start focusing', (tester) async {
    await pumpStats(tester, withSession: false);
    expect(find.text('No focus sessions yet'), findsOneWidget);
    await tester.tap(find.text('Start focusing'));
    expect(startFocusingTaps, 1);
  });

  testWidgets('section titles are headings', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpStats(tester);
    for (final title in ['LAST 7 DAYS', 'BY TAG', 'HISTORY']) {
      expect(
        tester.getSemantics(find.text(title)),
        matchesSemantics(label: title, isHeader: true),
      );
    }
    handle.dispose();
  });

  testWidgets('deletes a session after confirmation', (tester) async {
    final controller = await pumpStats(tester);
    // The day panel and History both list today's session.
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete 25m Coding session (~9:00 AM)?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(controller.summary!.history, isEmpty);
  });

  testWidgets('KPI labels stay on one line at 320dp and 1.35x', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpStats(tester);
    tester.view.physicalSize = const Size(960, 4200);
    await tester.pump();
    // bodySecondary is 20dp per line; two lines would mean a mid-word break.
    expect(
      tester.getSize(find.text('Sessions today')).height,
      lessThan(20 * 1.35 * 1.5),
    );
    expect(tester.takeException(), isNull);
  });

  for (final (label, theme) in [
    ('dark', AppTheme.dark),
    ('light', AppTheme.light),
  ]) {
    testWidgets('meets tap target, label and contrast guidelines ($label)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpStats(tester, theme: theme);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
