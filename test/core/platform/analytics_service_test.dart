import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/analytics_service.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../../helpers/fake_channels.dart';

void main() {
  late List<MethodCall> calls;

  // The native side builds each event and hands it back, so Dart can edit it.
  setUp(() {
    calls = recordCalls('posthog_flutter', (call) {
      if (call.method != 'buildEvent') return null;
      final event = call.arguments as Map<Object?, Object?>;
      return {...event, 'event': event['eventName'], 'uuid': 'id'};
    });
  });

  AnalyticsService service({String token = 'phc_test', bool debug = false}) =>
      AnalyticsService(token: token, isDebugBuild: debug);

  Iterable<String> methods() => calls.map((call) => call.method);

  List<Map<Object?, Object?>> sent() => [
    for (final call in calls)
      if (call.method == 'sendBuiltEvent')
        call.arguments as Map<Object?, Object?>,
  ];

  test('nothing reaches PostHog without a yes', () async {
    final analytics = service();
    await analytics.init(enabled: false);
    analytics
      ..log('timer_start')
      ..logScreen('stats');
    await analytics.flush();
    await pumpEventQueue();
    expect(calls, isEmpty);
  });

  test('a debug build or a build without the token sends nothing', () async {
    for (final analytics in [
      AnalyticsService(),
      service(debug: true),
      service(token: ''),
    ]) {
      await analytics.init(enabled: true);
      analytics.log('timer_start');
    }
    await pumpEventQueue();
    expect(calls, isEmpty);
  });

  test('a yes sends events; a no replaces the id and stops', () async {
    final analytics = service();
    addTearDown(() => analytics.setEnabled(false));
    await analytics.init(enabled: true);
    final config = calls.single.arguments as Map<Object?, Object?>;
    expect(config, containsPair('host', 'https://eu.i.posthog.com'));
    expect(config, containsPair('flushAt', 1));
    expect(config, containsPair('sessionReplay', false));

    analytics
      ..log('timer_start', {'type': 'focus'})
      ..logScreen('stats');
    await analytics.flush();
    expect(methods().last, 'flush');
    expect(sent().map((event) => event['event']), ['timer_start', r'$screen']);

    calls.clear();
    await analytics.setEnabled(false);
    analytics.log('timer_start');
    await pumpEventQueue();
    expect(methods(), ['reset', 'close']);
  });

  test('an error report carries the type but never the text', () async {
    final analytics = service();
    addTearDown(() => analytics.setEnabled(false));
    await analytics.init(enabled: true);
    await Posthog().captureException(
      error: StateError('Secret'),
      stackTrace: StackTrace.empty,
      properties: {'flutter_error_details': 'Secret'},
    );
    final report = '${sent().single}';
    expect(report, contains('StateError'));
    expect(report, isNot(contains('Secret')));
  });
}
