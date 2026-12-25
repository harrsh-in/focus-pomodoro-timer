import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_motion.dart';
import 'package:pomodoro/core/widgets/fade_on_change.dart';
import 'package:pomodoro/core/widgets/reveal.dart';
import 'package:pomodoro/core/widgets/swipe_steps.dart';

const _content = Key('content');

void main() {
  testWidgets('a new value fades in, the same value does not', (tester) async {
    Future<double> opacityOf(int value) async {
      await tester.pumpWidget(
        FadeOnChange(value: value, child: const SizedBox()),
      );
      return tester
          .widget<FadeTransition>(find.byType(FadeTransition))
          .opacity
          .value;
    }

    expect(await opacityOf(1), 1);
    expect(await opacityOf(1), 1);
    expect(await opacityOf(2), 0);
    await tester.pumpAndSettle();
    expect(await opacityOf(2), 1);
  });

  testWidgets('a revealed child grows in and shrinks away', (tester) async {
    Future<double> heightAfter(Widget? child, Duration time) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Column(children: [Reveal(child: child)]),
        ),
      );
      await tester.pump(time);
      return tester.getSize(find.byType(Reveal)).height;
    }

    const row = SizedBox(height: 50, width: 50);
    await heightAfter(null, Duration.zero);
    expect(await heightAfter(row, AppMotion.fade), inExclusiveRange(0, 50));
    await tester.pumpAndSettle();
    expect(await heightAfter(row, Duration.zero), 50);
    expect(await heightAfter(null, AppMotion.fade), inExclusiveRange(0, 50));
    await tester.pumpAndSettle();
    expect(await heightAfter(null, Duration.zero), 0);
  });

  group('SwipeSteps', () {
    late List<String> steps;
    setUp(() => steps = []);

    Future<void> pump(
      WidgetTester tester, {
      bool hasNext = true,
      bool disableAnimations = false,
    }) => tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SwipeSteps(
            onPrevious: () => steps.add('previous'),
            onNext: hasNext ? () => steps.add('next') : null,
            child: const SizedBox.expand(key: _content),
          ),
        ),
      ),
    );

    double offset(WidgetTester tester) =>
        tester.getTopLeft(find.byKey(_content)).dx;

    // Drags in two moves, as the first one only starts the drag, and keeps the finger down.
    Future<TestGesture> drag(WidgetTester tester, double distance) async {
      final gesture = await tester.startGesture(const Offset(400, 300));
      await gesture.moveBy(Offset(distance.sign * kDragSlopDefault, 0));
      await gesture.moveBy(Offset(distance, 0));
      await tester.pump();
      return gesture;
    }

    testWidgets('a long drag steps; new content comes from the far side', (
      tester,
    ) async {
      await pump(tester);
      final gesture = await drag(tester, -100);
      expect(offset(tester), lessThan(0));
      expect(steps, isEmpty);

      await gesture.up();
      await tester.pump();
      expect(steps, ['next']);
      expect(offset(tester), greaterThan(0));
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
    });

    testWidgets('a short drag springs back, a flick steps', (tester) async {
      await pump(tester);
      await (await drag(tester, 30)).up();
      await tester.pumpAndSettle();
      expect(steps, isEmpty);
      expect(offset(tester), 0);

      await tester.fling(find.byType(SwipeSteps), const Offset(50, 0), 1000);
      await tester.pumpAndSettle();
      expect(steps, ['previous']);
    });

    testWidgets('with no step on that side the content hardly moves', (
      tester,
    ) async {
      await pump(tester, hasNext: false);
      final gesture = await drag(tester, -100);
      expect(offset(tester), inExclusiveRange(-20, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(steps, isEmpty);
    });

    testWidgets('with reduced motion it steps without moving', (tester) async {
      await pump(tester, disableAnimations: true);
      final gesture = await drag(tester, 100);
      expect(offset(tester), 0);
      await gesture.up();
      await tester.pump();
      expect(offset(tester), 0);
      expect(steps, ['previous']);
    });
  });
}
