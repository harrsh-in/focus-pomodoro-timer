import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/features/stats/presentation/widgets/focus_heatmap.dart';

import '../../../../helpers/present.dart';

void main() {
  // A Wednesday, so Thursday to Sunday of the last column lie in the future.
  final today = DateTime(2026, 12, 9);
  final picked = <DateTime>[];

  setUp(picked.clear);

  Future<void> pumpHeatmap(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: FocusHeatmap(
              days: const {
                '2026-12-08': (sec: 6000, sessions: 4),
                '2026-12-02': (sec: 600, sessions: 1),
              },
              today: today,
              goal: const Duration(minutes: 100),
              selected: today,
              onSelect: picked.add,
            ),
          ),
        ),
      ),
    ),
  );

  Finder grid() => find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint &&
        '${widget.painter.runtimeType}' == 'HeatmapPainter',
  );

  // Centre of the cell at [col] and [row], from the painted size: 12 weeks span 2 * 2dp padding, 11 gaps of 3dp and a 16dp month row.
  Offset center(WidgetTester tester, int column, int row) {
    final box = tester.getRect(grid());
    final cell = (box.width - 4 - 33) / 12;
    return box.topLeft +
        Offset(
          2 + column * (cell + 3) + cell / 2,
          18 + row * (cell + 3) + cell / 2,
        );
  }

  testWidgets('a tap selects the nearest cell and never a future day', (
    tester,
  ) async {
    await pumpHeatmap(tester);
    await tester.tapAt(center(tester, 11, 1));
    // In the gap, closer to the left cell.
    await tester.tapAt(center(tester, 10, 4) + const Offset(7, 0));
    // Saturday of the current week is later than today.
    await tester.tapAt(center(tester, 11, 5));
    expect(picked, [
      DateTime(2026, 12, 8),
      DateTime(2026, 12, 4),
      DateTime(2026, 12, 9),
    ]);
  });

  testWidgets('a rebuild with the same data does not paint again', (
    tester,
  ) async {
    CustomPainter painter() =>
        present(tester.widget<CustomPaint>(grid()).painter);
    await pumpHeatmap(tester);
    final before = painter();
    await pumpHeatmap(tester);
    expect(painter().shouldRepaint(before), isFalse);
  });

  testWidgets('cells have spoken labels and the goal is named', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHeatmap(tester);
    expect(
      find.semantics.byLabel(
        'Tue, Dec 8: 1 hour 40 minutes, 4 sessions, goal met',
      ),
      findsOneWidget,
    );
    expect(
      find.semantics.byLabel('Wed, Dec 2: 10 minutes, 1 session'),
      findsOneWidget,
    );
    expect(find.semantics.byLabel('Mon, Dec 7: no focus'), findsOneWidget);
    // Future days have no cell.
    expect(find.semantics.byLabel(RegExp('Dec 10')), findsNothing);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('<50m'), findsOneWidget);
    expect(find.text('50m+'), findsOneWidget);
    expect(find.text('1h 40m goal'), findsOneWidget);
    expect(
      find.text(
        '2 active days · Best: Tue, Dec 8 (1h 40m) · Longest streak 1d',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('the year view scrolls and opens at today', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHeatmap(tester);
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(FocusHeatmap),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.axisDirection, AxisDirection.left);
    expect(scrollable.position.pixels, 0);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    // One node per week in the year view.
    expect(
      find.semantics.byLabel(
        'Week of Mon, Dec 7: 1 hour 40 minutes, 1 active day',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });
}
