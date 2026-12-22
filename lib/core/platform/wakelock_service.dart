import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on while a timer runs, if the user enabled it.
class WakelockService {
  bool _enabled = false;

  Future<void> setEnabled(bool enabled) async {
    if (enabled == _enabled) return;
    _enabled = enabled;
    await WakelockPlus.toggle(enable: enabled);
  }
}
