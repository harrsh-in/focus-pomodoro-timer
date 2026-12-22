import 'package:flutter/services.dart';

/// The home screen widget and the notification buttons (TimerWidget.kt,
/// TimerActions.kt). Dart sends what the widget shows; the native side sends
/// back taps as actions: `pause`, `resume`, `start` and `tick` (an interval
/// ended), each with the time of the tap.
class TimerWidgetService {
  static const _channel = MethodChannel('com.harrsh.pomodoroapp/timer_widget');

  /// What the widget shows. A running interval passes [endsAtEpochMs]; every
  /// other [status] passes [remainingMs], the time it shows frozen.
  Future<void> update({
    required String status,
    required String title,
    required int? endsAtEpochMs,
    required int? remainingMs,
    required bool isBreak,
  }) => _channel.invokeMethod<void>('update', {
    'status': status,
    'title': title,
    'endsAtEpochMs': endsAtEpochMs,
    'remainingMs': remainingMs,
    'isBreak': isBreak,
  });

  /// The app theme setting: `dark`, `light` or `system`.
  Future<void> setTheme(String mode) =>
      _channel.invokeMethod<void>('theme', mode);

  /// Runs [handler] for each action while this engine is alive, with the
  /// time of the tap. It returns false when the app must open to do it.
  void onAction(Future<bool> Function(String action, int atMs) handler) {
    _channel.setMethodCallHandler((call) {
      final args = call.arguments as Map;
      return handler(args['action'] as String, args['atMs'] as int);
    });
  }

  /// Tells the native side a headless run is over, so it can shut the engine
  /// down. [handled] false means the app must open.
  Future<void> done({required bool handled}) =>
      _channel.invokeMethod<void>('done', handled);
}
