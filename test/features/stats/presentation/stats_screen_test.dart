import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/features/stats/data/stats_repository.dart';
import 'package:pomodoro/features/stats/presentation/stats_controller.dart';
import 'package:pomodoro/features/stats/presentation/stats_screen.dart';

import '../../../helpers/fake_platform.dart';
import '../../../helpers/present.dart';
import '../../../helpers/test_database.dart';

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
    List<Map<String, Object?>> extraRows = const [],
    ThemeData? theme,
  }) async {
    final (database, controller) = present(
      await tester.runAsync(() async {
        final database = await openTestDatabase();
        if (withSession) {
          final day = sessionDay ?? now;
          final end = DateTime(day.year, day.month, day.day, 9, 25);
          await insertSession(database, {
            'id': 's1',
            'tag_id': 'coding',
            'session_type': 'focus',
            'planned_duration_sec': 1500,
            'actual_duration_sec': 1500,
            'completed_at_ms': end.millisecondsSinceEpoch,
            'started_at_ms':
                startedAtMs ?? end.millisecondsSinceEpoch - 1500000,
            'local_day_key': FocusSessionRecord.formatDayKey(day),
          });
        }
        for (final row in extraRows) {
          await insertSession(database, row);
        }
        final controller = StatsController(
          StatsRepository(database),
          analytics: FakeAnalyticsService(),
          clock: () => today ?? now,
        );
        await controller.refresh();
        return (database, controller);
      }),
    );
    addTearDown(() => tester.runAsync(database.close));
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
    expect(find.text('Today · 25m · 1 session'), findsOneWidget);
    expect(find.text('Coding'), findsWidgets);
    expect(find.text('9:00 AM – 9:25 AM'), findsWidgets);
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
    expect(find.text('9:00 AM – 9:25 AM'), findsWidgets);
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

  testWidgets(
    'a swipe opens the other tab, and on the day panel the day before',
    (tester) async {
      await pumpStats(
        tester,
        sessionDay: DateTime(2026, 12, 12),
        today: DateTime(2026, 12, 13, 18),
      );
      await tester.fling(
        find.text('Today · No focus'),
        const Offset(200, 0),
        800,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Yesterday · 25m · 1 session'), findsOneWidget);

      await tester.fling(find.text('Focus today'), const Offset(-200, 0), 800);
      await tester.pumpAndSettle();
      expect(find.text('Focus today'), findsNothing);
      expect(find.textContaining('Showing the last 30 days.'), findsOneWidget);
      await tester.fling(
        find.textContaining('Showing the last'),
        const Offset(200, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(find.text('Focus today'), findsOneWidget);
    },
  );

  testWidgets('History groups intervals into a cycle card', (tester) async {
    int at(int hour, int minute) =>
        DateTime(2026, 12, 13, hour, minute).millisecondsSinceEpoch;
    Map<String, Object?> row(
      String id,
      String type,
      String outcome,
      int round,
      int start,
      int end,
      int actualMin,
      int plannedMin,
    ) => {
      'id': id,
      'tag_id': type == 'focus' ? 'coding' : null,
      'session_type': type,
      'planned_duration_sec': plannedMin * 60,
      'actual_duration_sec': actualMin * 60,
      'completed_at_ms': end,
      'local_day_key': '2026-12-13',
      'started_at_ms': start,
      'cycle_start_ms': at(9, 0),
      'round_number': round,
      'total_rounds': 4,
      'outcome': outcome,
    };
    // 25m focus paused 5m, 2m wait, 5m break, 3m wait, focus skipped at 3m.
    await pumpStats(
      tester,
      withSession: false,
      extraRows: [
        row('a', 'focus', 'completed', 1, at(9, 0), at(9, 30), 25, 25),
        row('b', 'shortBreak', 'completed', 1, at(9, 32), at(9, 37), 5, 5),
        row('c', 'focus', 'skipped', 2, at(9, 40), at(9, 43), 3, 25),
        row('d', 'shortBreak', 'stopped', 2, at(9, 44), at(9, 46), 2, 5),
      ],
    );
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Cycle · 1 of 4 rounds'), findsOneWidget);
    expect(find.text('28m focus'), findsOneWidget);
    expect(find.text('9:00 AM–9:46 AM · Breaks 7m'), findsOneWidget);
    expect(
      find.textContaining('Tap a day on the heatmap for older days.'),
      findsOneWidget,
    );

    expect(find.text('Skipped at 3m'), findsNothing);
    await tester.tap(find.text('Cycle · 1 of 4 rounds'));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 · Focus · Coding'), findsOneWidget);
    expect(find.text('Round 1 · Short break'), findsOneWidget);
    expect(find.text('Skipped at 3m'), findsOneWidget);
    expect(find.text('9:40 AM – 9:43 AM'), findsOneWidget);
    expect(find.text('Stopped at 2m'), findsOneWidget);

    // Only focus time that ran counts in stats, whatever its outcome.
    for (final (index, title, place) in [
      (1, 'Delete 5m short break (9:32 AM)?', 'history'),
      (2, 'Delete skipped focus (9:40 AM)?', 'stats'),
    ]) {
      await tester.tap(find.byTooltip('Delete').at(index));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining('from your $place.'), findsOneWidget);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a collapsed cycle card is one labelled, expandable control', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final end = DateTime(2026, 12, 13, 9, 30).millisecondsSinceEpoch;
    await pumpStats(
      tester,
      withSession: false,
      extraRows: [
        {
          'id': 'a',
          'session_type': 'focus',
          'planned_duration_sec': 1500,
          'actual_duration_sec': 1500,
          'completed_at_ms': end,
          'local_day_key': '2026-12-13',
          'started_at_ms': end - 1500000,
          'cycle_start_ms': end - 1500000,
          'round_number': 1,
          'total_rounds': 4,
        },
      ],
    );
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text('Cycle · 1 of 4 rounds'));
    expect(node.label, contains('Cycle · 1 of 4 rounds'));
    expect(node.label, contains('25m focus'));
    handle.dispose();
  });

  testWidgets('insights show once there is data for one', (tester) async {
    await pumpStats(
      tester,
      extraRows: [
        {'id': 'last-week', 'local_day_key': '2026-12-02'},
      ],
    );
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('This week 25m vs last week 25m (+0%)'), findsOneWidget);
  });

  testWidgets('empty state offers a way to start focusing', (tester) async {
    await pumpStats(tester, withSession: false);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('No focus sessions yet'), findsOneWidget);
    await tester.tap(find.text('Start focusing'));
    expect(startFocusingTaps, 1);
  });

  testWidgets('section titles are headings', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpStats(tester);
    for (final title in ['Focus days', 'Last 7 days', 'By tag']) {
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
    expect(find.text('Delete 25m Coding session (9:00 AM)?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(controller.summary?.intervals, isEmpty);
  });

  testWidgets('KPI labels stay on one line at 320dp and 1.35x', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpStats(tester);
    tester.view.physicalSize = const Size(960, 4200);
    await tester.pump();
    // bodySecondary is 18dp per line; two lines would mean a mid-word break.
    expect(
      tester.getSize(find.text('Sessions today')).height,
      lessThan(18 * 1.35 * 1.5),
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
