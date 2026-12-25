import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// Usage events and crash reports through PostHog, in its EU cloud. They carry a random id, never who the user is.
///
/// Never pass personal data: no tag names, no free text, no user id. Event values are fixed names and numbers only. PostHog starts only after the user says yes, and drops every call while it is not running. A debug build, or a build without dart_defines.json, has no token, so it never starts.
class AnalyticsService {
  AnalyticsService([
    this._token = kDebugMode
        ? ''
        : const String.fromEnvironment('POSTHOG_TOKEN'),
  ]);

  final String _token;

  // Turning off also drops the random id, so later events cannot be linked to earlier ones.
  Future<void> setEnabled(bool enabled) async {
    if (!enabled) {
      await Posthog().reset();
      return Posthog().close();
    }
    final config = PostHogConfig(_token, beforeSend: [_dropErrorText])
      ..host = 'https://eu.i.posthog.com'
      ..personProfiles = PostHogPersonProfiles.never
      ..disableGeoIp = true
      // Each event goes out at once, so almost nothing is left to send when the user turns sharing off.
      ..flushAt = 1
      ..preloadFeatureFlags = false
      ..surveys = false;
    config.errorTrackingConfig
      ..captureFlutterErrors = true
      ..capturePlatformDispatcherErrors = true
      ..captureIsolateErrors = true
      ..captureNativeExceptions = true;
    await Posthog().setup(config);
  }

  // An error text can hold what the user typed, such as the tag name in a failed save. The error type and the code trace are enough to find the bug.
  static PostHogEvent _dropErrorText(PostHogEvent event) {
    event.properties?.remove('flutter_error_details');
    if (event.properties?[r'$exception_list'] case final List<Object?> errors) {
      for (final error in errors.whereType<Map<Object?, Object?>>()) {
        error['value'] = 'Removed for privacy';
      }
    }
    return event;
  }

  // Hands every event to the native side. A headless run needs it before its engine stops.
  Future<void> flush() => Posthog().flush();

  void log(String name, [Map<String, Object>? parameters]) =>
      unawaited(Posthog().capture(eventName: name, properties: parameters));

  void screen(String name) => unawaited(Posthog().screen(screenName: name));
}
