import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Anonymous usage events and crash reports through Firebase.
///
/// Never pass personal data: no tag names, no free text, no user id. Event
/// values are fixed names and numbers only. Nothing is collected in debug
/// builds, or when the user turns sharing off in Settings. A build without
/// google-services.json has no Firebase app and collects nothing.
class AnalyticsService {
  /// Starts Firebase and sends uncaught errors to Crashlytics.
  Future<void> init({required bool enabled}) async {
    try {
      await Firebase.initializeApp();
    } on Exception {
      return; // no google-services.json: the app works without Firebase
    }
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    await setEnabled(enabled);
  }

  /// Turning off also clears the anonymous app instance id on the device.
  Future<void> setEnabled(bool enabled) async {
    if (Firebase.apps.isEmpty) return;
    final on = enabled && !kDebugMode;
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(on);
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(on);
    if (!enabled) await FirebaseAnalytics.instance.resetAnalyticsData();
  }

  void log(String name, [Map<String, Object>? parameters]) {
    if (Firebase.apps.isEmpty) return;
    unawaited(
      FirebaseAnalytics.instance.logEvent(name: name, parameters: parameters),
    );
  }
}
