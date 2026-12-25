import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/wakelock_service.dart';

void main() {
  test('only a change reaches the plugin', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel =
        'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var toggles = 0;
    messenger.setMockMessageHandler(channel, (_) async {
      toggles++;
      return const StandardMessageCodec().encodeMessage([null]);
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));

    final service = WakelockService();
    await service.setEnabled(false);
    await service.setEnabled(true);
    await service.setEnabled(true);
    await service.setEnabled(false);
    expect(toggles, 2);
  });
}
