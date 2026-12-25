import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// Anonymous usage events and crash reports through PostHog, in its EU cloud.
///
/// Never pass personal data: no tag names, no free text, no user id. Event values are fixed names and numbers only. PostHog starts only after the user says yes, and drops every call while it is not running. A debug build, or a build without dart_defines.json, has no token, so it never starts.
class AnalyticsService {
  AnalyticsService([
    this._token = kDebugMode
        ? ''
        : const String.fromEnvironment('POSTHOG_TOKEN'),
  ]);

  final String _token;

  // Turning off also drops the anonymous id, so later events cannot be linked to earlier ones.
  Future<void> setEnabled(bool enabled) async {
    if (!enabled) {
      await Posthog().reset();
      return Posthog().close();
    }
    final config = PostHogConfig(_token)
      ..host = 'https://eu.i.posthog.com'
      ..personProfiles = PostHogPersonProfiles.never
      ..disableGeoIp = true
      ..preloadFeatureFlags = false
      ..surveys = false;
    config.errorTrackingConfig
      ..captureFlutterErrors = true
      ..capturePlatformDispatcherErrors = true
      ..captureIsolateErrors = true
      ..captureNativeExceptions = true;
    await Posthog().setup(config);
  }

  void log(String name, [Map<String, Object>? parameters]) =>
      unawaited(Posthog().capture(eventName: name, properties: parameters));

  void screen(String name) => unawaited(Posthog().screen(screenName: name));
}
