import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/core/theme/app_theme.dart';
import 'package:pomodoro/core/widgets/segmented_bar.dart';

void main() {
  const items = [
    SegmentedBarItem(value: 1, label: 'One'),
    SegmentedBarItem(value: 2, label: 'Two', semanticLabel: 'Second'),
  ];

  Future<void> pumpBar(WidgetTester tester, ValueChanged<int>? onSelected) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SegmentedBar<int>(
              items: items,
              selected: 1,
              onSelected: onSelected,
            ),
          ),
        ),
      );

  testWidgets('reports selection and taps through', (tester) async {
    final handle = tester.ensureSemantics();
    int? tapped;
    await pumpBar(tester, (value) => tapped = value);
    expect(
      tester.getSemantics(find.bySemanticsLabel('One')),
      matchesSemantics(
        label: 'One',
        isButton: true,
        isSelected: true,
        isEnabled: true,
        hasEnabledState: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Two'));
    expect(tapped, 2);
    expect(find.bySemanticsLabel('Second'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('disabled bar dims unselected labels', (tester) async {
    await pumpBar(tester, null);
    Color? colorOf(String text) => tester
        .widget<AnimatedDefaultTextStyle>(
          find
              .ancestor(
                of: find.text(text),
                matching: find.byType(AnimatedDefaultTextStyle),
              )
              .first,
        )
        .style
        .color;
    expect(colorOf('Two'), AppColors.dark.borderInteractive);
    expect(colorOf('One'), AppColors.dark.textPrimary);
  });
}
