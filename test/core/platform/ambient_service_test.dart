import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/ambient_service.dart';

import '../../helpers/fake_channels.dart';

void main() {
  test('sync and preview reach the native side, None has no preview', () async {
    final calls = recordCalls('com.harrsh.pomodoroapp/ambient');
    final service = AmbientService();
    await service.sync(
      soundId: 'rain',
      volume: 50,
      endsAtEpochMs: 1000,
      title: 'Focus',
    );
    await service.preview('none', 50);
    await service.preview('wind', 30);

    expect(calls.map((call) => [call.method, call.arguments]), [
      [
        'sync',
        {
          'soundId': 'rain',
          'volume': 50,
          'endsAtEpochMs': 1000,
          'title': 'Focus',
        },
      ],
      [
        'preview',
        {'soundId': 'wind', 'volume': 30},
      ],
    ]);
  });
}
