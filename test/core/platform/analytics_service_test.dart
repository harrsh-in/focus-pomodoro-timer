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

  test('a yes starts PostHog in the EU, a no clears the id and stops it', () async {
    // The native side builds each event, and Dart cleans it before it is sent.
    final calls = recordCalls('posthog_flutter', (call) {
      if (call.method != 'buildEvent') return null;
      final event = call.arguments as Map;
      return {...event, 'event': event['eventName'], 'uuid': '1'};
    });
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = flutterHandler);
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
    final error = StateError('could not save Secret Project');
    service.log('timer_start', {'type': 'focus'});
    present(PlatformDispatcher.instance.onError)(error, StackTrace.current);
    FlutterError.reportError(FlutterErrorDetails(exception: error));
    await service.flush();
    final sent = [
      for (final call in calls)
        if (call.method == 'sendBuiltEvent') call.arguments as Map,
    ];
    expect(sent.map((event) => event['event']), [
      'timer_start',
      r'$exception',
      r'$exception',
    ]);
    expect(sent.first['properties'], containsPair('type', 'focus'));
    expect('${sent.last}', contains('StateError'));
    expect('$sent', isNot(contains('Secret Project')));
    expect(calls.last.method, 'flush');

    calls.clear();
    await service.setEnabled(false);
    expect(calls.map((call) => call.method), ['reset', 'close']);
  });
}
