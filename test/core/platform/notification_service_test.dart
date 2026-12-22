import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('chime channels play the bundled raw sound', () {
    final channel = NotificationService.channelFor(
      chimeId: 'woodblock',
      vibrate: true,
    );
    expect(channel.id, 'timer_woodblock_vibrate');
    expect(channel.playSound, isTrue);
    expect(channel.sound, isA<RawResourceAndroidNotificationSound>());
    expect(channel.sound!.sound, 'woodblock');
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
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel(
      'com.harrsh.pomodoroapp/progress_notification',
    );
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final service = NotificationService(await SharedPreferences.getInstance());

    await service.showProgress(title: 'Focus · Round 1 of 4', remainingMs: 5);
    await service.cancelProgress();

    expect(calls.map((c) => c.method), ['show', 'cancel']);
    expect(calls.first.arguments, {
      'title': 'Focus · Round 1 of 4',
      'endsAtEpochMs': null,
      'remainingMs': 5,
    });
  });

  /// A service on a fake plugin channel. Records every call; the alerts
  /// channel [channelImportance] is what the system reports for it.
  Future<(NotificationService, List<String>)> pumpService({
    int channelImportance = 4,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments;
          calls.add(
            call.method == 'cancel'
                ? 'cancel ${(args as Map)['id']}'
                : call.method,
          );
          return switch (call.method) {
            'canScheduleExactNotifications' => true,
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
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    return (NotificationService(await SharedPreferences.getInstance()), calls);
  }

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

    expect(calls.where((c) => c.startsWith('cancel') || c == 'zonedSchedule'), [
      'cancel 1',
      'cancel 3',
      'zonedSchedule',
      'cancelAllPendingNotifications',
    ]);
  });
}
