import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// Usage events and crash reports through PostHog (EU servers).
///
/// Never pass personal data: no tag names, no free text, no user id. Event values are fixed names and numbers only. Nothing is sent before the user says yes, after a no, in debug builds, or in a build without the PostHog token.
class AnalyticsService {
  // Set at build time with --dart-define-from-file=.env.
  AnalyticsService({
    this._token = const String.fromEnvironment('POSTHOG_PROJECT_TOKEN'),
    this._isDebugBuild = kDebugMode,
  });

  final String _token;
  final bool _isDebugBuild;
  bool _isRunning = false;

  Future<void> init({required bool enabled}) {
    if (_isDebugBuild && _token.isEmpty) {
      developer.log(
        'POSTHOG_PROJECT_TOKEN variable required by PostHog is missing or un-configured, this causes events to be silently missed. This error stops appearing once POSTHOG_PROJECT_TOKEN is configured',
        name: 'PostHog',
        level: 1000,
      );
    }
    return setEnabled(enabled);
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled == _isRunning) return;
    if (!enabled) {
      _isRunning = false;
      // Reset replaces the random id. Close stops the SDK: an opt-out alone would keep its upload queue running.
      await Posthog().reset();
      return Posthog().close();
    }
    if (_isDebugBuild || _token.isEmpty) return;
    final config = PostHogConfig(_token, beforeSend: [_removeErrorText])
      // Fixed, because the SDK falls back to the US servers without it.
      ..host = 'https://eu.i.posthog.com'
      // Each event goes out at once, so almost nothing is left to send when the user turns sharing off.
      ..flushAt = 1
      // Not used, so no requests for them.
      ..preloadFeatureFlags = false
      ..surveys = false;
    config.errorTrackingConfig
      ..captureFlutterErrors = true
      ..capturePlatformDispatcherErrors = true
      ..captureIsolateErrors = true
      ..captureNativeExceptions = true
      ..captureNativeCrashes = true;
    await Posthog().setup(config);
    _isRunning = true;
  }

  // An error text can hold what the user typed, such as the tag name in a failed save. The error type and the code trace are enough to find the bug.
  static PostHogEvent _removeErrorText(PostHogEvent event) {
    event.properties?.remove('flutter_error_details');
    if (event.properties?[r'$exception_list'] case final List<Object?> errors) {
      for (final error in errors.whereType<Map<Object?, Object?>>()) {
        error['value'] = 'Removed for privacy';
      }
    }
    return event;
  }

  // Sends what still waits. A headless run needs it before its engine stops.
  Future<void> flush() async {
    if (_isRunning) await Posthog().flush();
  }

  void log(String name, [Map<String, Object>? properties]) {
    if (!_isRunning) return;
    unawaited(Posthog().capture(eventName: name, properties: properties));
  }

  void logScreen(String name) {
    if (_isRunning) unawaited(Posthog().screen(screenName: name));
  }
}
