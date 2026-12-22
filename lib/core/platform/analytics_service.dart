import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Anonymous usage events and crash reports through Firebase.
///
/// Never pass personal data: no tag names, no free text, no user id. Event
/// values are fixed names and numbers only. Nothing is collected in debug
/// builds, or when the user turns sharing off in Settings.
class AnalyticsService {
  /// Starts Firebase and sends uncaught errors to Crashlytics.
  Future<void> init({required bool enabled}) async {
    await Firebase.initializeApp();
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    await setEnabled(enabled);
  }

  /// Turning off also clears the anonymous app instance id on the device.
  Future<void> setEnabled(bool enabled) async {
    final on = enabled && !kDebugMode;
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(on);
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(on);
    if (!enabled) await FirebaseAnalytics.instance.resetAnalyticsData();
  }

  void log(String name, [Map<String, Object>? parameters]) => unawaited(
    FirebaseAnalytics.instance.logEvent(name: name, parameters: parameters),
  );
}
