import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/app.dart';

void main() {
  testWidgets('shows the three navigation tabs', (tester) async {
    await tester.pumpWidget(const PomodoroApp());
    expect(find.text('Timer'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
