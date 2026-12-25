import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/timer_widget_service.dart';

import '../../helpers/fake_channels.dart';

void main() {
  const channel = 'com.harrsh.pomodoroapp/timer_widget';

  test('state, theme and done reach the native side', () async {
    final calls = recordCalls(channel);
    final service = TimerWidgetService();
    await service.update(
      status: 'running',
      title: 'Focus',
      endsAtEpochMs: 1000,
      remainingMs: null,
      isBreak: false,
    );
    await service.setTheme('dark');
    await service.done(handled: true);

    expect(calls.map((call) => [call.method, call.arguments]), [
      [
        'update',
        {
          'status': 'running',
          'title': 'Focus',
          'endsAtEpochMs': 1000,
          'remainingMs': null,
          'isBreak': false,
        },
      ],
      ['theme', 'dark'],
      ['done', true],
    ]);
  });

  test('a tap calls the handler and its answer goes back', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final actions = <(String, int)>[];
    TimerWidgetService().onAction((action, atMs) async {
      actions.add((action, atMs));
      return false;
    });
    expect(await sendAction('pause', atMs: 5), isFalse);
    expect(actions, [('pause', 5)]);
  });
}
