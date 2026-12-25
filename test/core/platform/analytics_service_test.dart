import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/analytics_service.dart';

import '../../helpers/fake_channels.dart';
import '../../helpers/present.dart';

void main() {
  final flutterHandler = FlutterError.onError;

  test('a debug build has no token, so a yes starts nothing', () async {
    final calls = recordCalls('posthog_flutter');
    await AnalyticsService().setEnabled(true);
    expect(calls, isEmpty);
    expect(FlutterError.onError, flutterHandler);
  });

  test(
    'a yes starts PostHog in the EU, a no clears the id and stops it',
    () async {
      final calls = recordCalls('posthog_flutter');
      final service = AnalyticsService('phc_test');
      await service.setEnabled(true);
      expect(calls.single.method, 'setup');
      expect(
        calls.single.arguments,
        allOf(
          containsPair('projectToken', 'phc_test'),
          containsPair('host', 'https://eu.i.posthog.com'),
          containsPair('personProfiles', 'never'),
          containsPair('disableGeoIp', true),
          containsPair('sessionReplay', false),
        ),
      );

      calls.clear();
      service.log('timer_start', {'type': 'focus'});
      present(PlatformDispatcher.instance.onError)(
        StateError('broken'),
        StackTrace.empty,
      );
      await pumpEventQueue();
      expect(calls.map((call) => call.method), ['capture', 'captureException']);
      expect(
        calls.first.arguments,
        allOf(
          containsPair('eventName', 'timer_start'),
          containsPair('properties', {
            'type': 'focus',
            r'$geoip_disable': true,
          }),
        ),
      );

      calls.clear();
      await service.setEnabled(false);
      expect(calls.map((call) => call.method), ['reset', 'close']);
      expect(FlutterError.onError, flutterHandler);
    },
  );
}
