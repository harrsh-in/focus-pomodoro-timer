import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/fake_channels.dart';
import 'helpers/fake_firebase.dart';

void main() {
  // Plugin channels without a fake of their own answer null, and the database is a real file in a folder of its own.
  setUp(() async {
    useFakeFirebase(hasConfig: false);
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    recordCalls('dexterous.com/flutter/local_notifications', (_) => true);
    SharedPreferences.setMockInitialValues({'settings.share_usage': false});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.allMessagesHandler = (channel, handler, message) {
      if (handler != null) return handler(message);
      if (channel.startsWith('flutter/')) {
        return messenger.delegate.send(channel, message);
      }
      return Future.value(
        const StandardMethodCodec().encodeSuccessEnvelope(null),
      );
    };
    addTearDown(() => messenger.allMessagesHandler = null);

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final folder = Directory.systemTemp.createTempSync('pomodoro_test');
    await databaseFactory.setDatabasesPath(folder.path);
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  testWidgets('main opens the app and follows widget taps and settings', (
    tester,
  ) async {
    final widgetCalls = recordCalls('com.harrsh.pomodoroapp/timer_widget');
    await tester.runAsync(app.main);
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);

    // Nothing runs, so Pause changes nothing but is handled.
    expect(await tester.runAsync(() => sendAction('pause', atMs: 0)), isTrue);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase Focus Duration'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timer'));
    await tester.pumpAndSettle();
    expect(find.text('30:00'), findsOneWidget);
    expect(
      widgetCalls.where((call) => call.method == 'theme').single.arguments,
      ThemeMode.system.name,
    );
  });

  test(
    'a widget tap with the app closed is applied without a screen',
    () async {
      final widgetCalls = recordCalls('com.harrsh.pomodoroapp/timer_widget');
      await app.timerAction(['pause', '0']);
      expect(widgetCalls.single.method, 'done');
      expect(widgetCalls.single.arguments, isTrue);
    },
  );
}
