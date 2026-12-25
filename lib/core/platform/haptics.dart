import 'package:flutter/services.dart';

// Kept outside the settings, so a widget needs no controller to know it.
var _isOn = true;

// Follows the Haptic Feedback setting.
void setHaptics({required bool isOn}) => _isOn = isOn;

// One light vibration for each tap, and each swipe that takes a step. Android leaves it out when the phone has touch feedback off.
void haptic() {
  if (_isOn) HapticFeedback.selectionClick();
}

// [tap] with a vibration. Null stays null, so a disabled button stays disabled.
VoidCallback? withHaptic(VoidCallback? tap) => tap == null
    ? null
    : () {
        haptic();
        tap();
      };
