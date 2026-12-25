import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Stands in for the native side of [channel] until the test ends, and returns the list its calls are added to. [answer] gives the reply, null by default.
List<MethodCall> recordCalls(
  String channel, [
  Object? Function(MethodCall call)? answer,
]) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final methodChannel = MethodChannel(channel);
  final calls = <MethodCall>[];
  messenger.setMockMethodCallHandler(methodChannel, (call) async {
    calls.add(call);
    return answer?.call(call);
  });
  addTearDown(() => messenger.setMockMethodCallHandler(methodChannel, null));
  return calls;
}

// Sends a tap on the home screen widget to Dart, and returns the answer.
Future<Object?> sendAction(String action, {required int atMs}) async {
  const codec = StandardMethodCodec();
  final reply = await TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        'com.harrsh.pomodoroapp/timer_widget',
        codec.encodeMethodCall(
          MethodCall('action', {'action': action, 'atMs': atMs}),
        ),
        null,
      );
  return reply == null ? null : codec.decodeEnvelope(reply);
}
