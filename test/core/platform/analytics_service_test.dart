import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/analytics_service.dart';

import '../../helpers/fake_firebase.dart';
import '../../helpers/present.dart';

void main() {
  final flutterHandler = FlutterError.onError;
  final platformHandler = PlatformDispatcher.instance.onError;
  tearDown(() {
    FlutterError.onError = flutterHandler;
    PlatformDispatcher.instance.onError = platformHandler;
  });

  test('without google-services.json nothing is sent', () async {
    final sent = useFakeFirebase(hasConfig: false);
    final service = AnalyticsService();
    await service.init(enabled: true);
    await service.setEnabled(true);
    service.log('timer_start');
    expect(sent, isEmpty);
    expect(FlutterError.onError, flutterHandler);
  });

  test('a debug build collects nothing, and a no clears the id', () async {
    final sent = useFakeFirebase();
    final service = AnalyticsService();
    await service.init(enabled: true);
    expect(sent, ['analytics false', 'crashlytics false']);

    sent.clear();
    await service.setEnabled(false);
    expect(sent, [
      'analytics false',
      'crashlytics false',
      'reset analytics id',
    ]);
  });

  test('events and uncaught errors go to Firebase', () async {
    final sent = useFakeFirebase();
    final service = AnalyticsService();
    await service.init(enabled: true);
    sent.clear();

    service.log('timer_start', {'type': 'focus'});
    final handled = present(PlatformDispatcher.instance.onError)(
      StateError('broken'),
      StackTrace.empty,
    );
    await pumpEventQueue();
    expect(handled, isTrue);
    expect(sent, [
      'event timer_start {type: focus}',
      'error Bad state: broken, fatal: true',
    ]);
  });
}
