import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/haptics.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final vibrations = <Object?>[];

  setUp(() {
    vibrations.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') vibrations.add(call.method);
      return null;
    });
  });
  tearDown(() {
    setHaptics(isOn: true);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('a tap vibrates once and still does its work', () {
    var taps = 0;
    withHaptic(() => taps++)?.call();
    expect(taps, 1);
    expect(vibrations, hasLength(1));
  });

  test('the setting turns it off', () {
    setHaptics(isOn: false);
    haptic();
    expect(vibrations, isEmpty);
  });

  test('a disabled button stays disabled', () {
    expect(withHaptic(null), isNull);
  });
}
