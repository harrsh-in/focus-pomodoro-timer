import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_channels.dart';

void main() {
  test('chime channels play the bundled raw sound', () {
    final channel = NotificationService.channelFor(
      chimeId: 'woodblock',
      vibrate: true,
    );
    expect(channel.id, 'timer_woodblock_vibrate');
    expect(channel.playSound, isTrue);
    expect(channel.sound, isA<RawResourceAndroidNotificationSound>());
    expect(channel.sound?.sound, 'woodblock');
    expect(channel.enableVibration, isTrue);
  });

  test('alarm ids never share the native progress notification id', () {
    expect({
      NotificationService.completionId,
      NotificationService.progressId,
      NotificationService.chainedId,
    }, hasLength(3));
  });

  test('"none" and unknown chimes are silent', () {
    for (final id in ['none', 'missing']) {
      final channel = NotificationService.channelFor(
        chimeId: id,
        vibrate: false,
      );
      expect(channel.id, 'timer_none_silent');
      expect(channel.playSound, isFalse);
      expect(channel.sound, isNull);
      expect(channel.enableVibration, isFalse);
    }
  });

  test('every chime and vibration combination has its own channel', () {
    final ids = {
      for (final chime in ['soft_bell', 'woodblock', 'digital_pulse', 'none'])
        for (final vibrate in [true, false])
          NotificationService.channelFor(chimeId: chime, vibrate: vibrate).id,
    };
    expect(ids, hasLength(8));
  });

  test('progress notification is sent to the native side', () async {
    SharedPreferences.setMockInitialValues({});
    final calls = recordCalls('com.harrsh.pomodoroapp/progress_notification');
    final service = NotificationService(await SharedPreferences.getInstance());

    await service.showProgress(title: 'Focus · Round 1 of 4', remainingMs: 5);
    await service.cancelProgress();

    expect(calls.map((call) => call.method), ['show', 'cancel']);
    expect(calls.first.arguments, {
      'title': 'Focus · Round 1 of 4',
      'endsAtEpochMs': null,
      'remainingMs': 5,
    });
  });

  // A service on a fake plugin channel, with the method names it called. [answers] replaces what the system reports.
  Future<(NotificationService, List<String>)> pumpService({
    int channelImportance = 4,
    Map<String, Object? Function()> answers = const {},
  }) async {
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final calls = <String>[];
    recordCalls('dexterous.com/flutter/local_notifications', (call) {
      final arguments = call.arguments;
      calls.add(switch (call.method) {
        'cancel' => 'cancel ${(arguments as Map)['id']}',
        'deleteNotificationChannel' => 'delete $arguments',
        final method => method,
      });
      final answer = answers[call.method];
      if (answer != null) return answer();
      return switch (call.method) {
        'initialize' ||
        'canScheduleExactNotifications' ||
        'areNotificationsEnabled' => true,
        'getNotificationChannels' => [
          {
            'id': 'timer_soft_bell_vibrate',
            'name': 'Timer alerts',
            'description': '',
            'showBadge': true,
            'importance': channelImportance,
            'bypassDnd': false,
            'playSound': true,
            'enableLights': false,
            'enableVibration': true,
            'ledColor': 0,
          },
        ],
        _ => null,
      };
    });
    return (NotificationService(await SharedPreferences.getInstance()), calls);
  }

  test('permissions are asked once, exact alarms only when needed', () async {
    final (service, calls) = await pumpService(
      answers: {
        'requestNotificationsPermission': () => true,
        'canScheduleExactNotifications': () => false,
      },
    );
    await service.init();
    expect(service.permissionAsked, isFalse);
    await service.requestPermissionOnce();
    await service.requestPermissionOnce();
    expect(service.permissionAsked, isTrue);
    expect(calls, [
      'initialize',
      'requestNotificationsPermission',
      'canScheduleExactNotifications',
      'requestExactAlarmsPermission',
    ]);
  });

  test('exact alarms can be checked and allowed later', () async {
    final (service, calls) = await pumpService(
      answers: {'canScheduleExactNotifications': () => false},
    );
    expect(await service.canAlertOnTime(), isFalse);
    await service.allowAlertsOnTime();
    expect(calls.last, 'requestExactAlarmsPermission');
  });

  test('blocked notifications send the caller to the in-app chime', () async {
    final (service, calls) = await pumpService(
      answers: {'areNotificationsEnabled': () => false},
    );
    final shown = await service.showCompletion(
      title: 'Done',
      body: 'Next',
      chimeId: 'soft_bell',
      vibrate: true,
    );
    expect(shown, isFalse);
    expect(calls, isNot(contains('show')));
  });

  test('a failed channel setup is tried again, and old channels go', () async {
    var isBroken = true;
    final (service, calls) = await pumpService(
      answers: {
        'createNotificationChannel': () =>
            isBroken ? throw PlatformException(code: 'busy') : null,
      },
    );
    Future<bool> schedule() => service.scheduleCompletion(
      atEpochMs: DateTime.now().millisecondsSinceEpoch + 300000,
      title: 'Done',
      body: 'Next',
      chimeId: 'woodblock',
      vibrate: true,
      chained: true,
    );
    await expectLater(schedule(), throwsA(isA<PlatformException>()));
    isBroken = false;
    expect(await schedule(), isTrue);
    expect(calls, contains('delete timer_soft_bell_vibrate'));

    await service.cancelChained();
    expect(calls.last, 'cancel 3');
  });

  test(
    'a blocked alerts channel sends the caller to the in-app chime',
    () async {
      for (final (importance, shown) in [(4, true), (0, false)]) {
        final (service, calls) = await pumpService(
          channelImportance: importance,
        );
        final result = await service.showCompletion(
          title: 'Done',
          body: 'Next',
          chimeId: 'soft_bell',
          vibrate: true,
        );
        expect(result, shown);
        expect(calls.contains('show'), shown);
      }
    },
  );

  test('alarm calls reach the plugin in call order', () async {
    final (service, calls) = await pumpService();

    await Future.wait([
      service.cancelCompletion(),
      service.scheduleCompletion(
        atEpochMs: DateTime.now().millisecondsSinceEpoch + 300000,
        title: 'Done',
        body: 'Next',
        chimeId: 'woodblock',
        vibrate: true,
      ),
      service.cancelAlarms(),
    ]);

    expect(
      calls.where(
        (call) => call.startsWith('cancel') || call == 'zonedSchedule',
      ),
      [
        'cancel 1',
        'cancel 3',
        'zonedSchedule',
        'cancelAllPendingNotifications',
      ],
    );
  });
}
