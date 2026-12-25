import 'package:firebase_analytics_platform_interface/firebase_analytics_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_crashlytics_platform_interface/firebase_crashlytics_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Replaces the native Firebase side. Returns the list of what was switched and sent, in order. [hasConfig] is false for a build without google-services.json.
List<String> useFakeFirebase({bool hasConfig = true}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  _sent.clear();
  MethodChannelFirebase.appInstances.clear();
  MethodChannelFirebase.isCoreInitialized = false;
  TestFirebaseCoreHostApi.setUp(_Core(hasConfig: hasConfig));
  FirebaseAnalyticsPlatform.instance = _Analytics();
  FirebaseCrashlyticsPlatform.instance = _Crashlytics();
  return _sent;
}

// One list for all tests: the Firebase plugins keep the first fake they meet.
final _sent = <String>[];

class _Core extends MockFirebaseApp {
  _Core({required this.hasConfig});

  final bool hasConfig;

  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [];

  @override
  Future<CoreFirebaseOptions> optionsFromResource() async {
    if (!hasConfig) throw PlatformException(code: 'missing');
    return super.optionsFromResource();
  }

  @override
  Future<CoreInitializeResponse> initializeApp(
    String appName,
    CoreFirebaseOptions initializeAppRequest,
  ) async {
    final response = await super.initializeApp(appName, initializeAppRequest);
    return CoreInitializeResponse(
      name: response.name,
      options: response.options,
      pluginConstants: {
        'plugins.flutter.io/firebase_crashlytics': {
          'isCrashlyticsCollectionEnabled': false,
        },
      },
    );
  }
}

class _Analytics extends FirebaseAnalyticsPlatform {
  @override
  FirebaseAnalyticsPlatform delegateFor({
    required FirebaseApp app,
    Map<String, dynamic>? webOptions,
  }) => this;

  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) async =>
      _sent.add('analytics $enabled');

  @override
  Future<void> resetAnalyticsData() async => _sent.add('reset analytics id');

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object?>? parameters,
    AnalyticsCallOptions? callOptions,
  }) async => _sent.add('event $name $parameters');
}

class _App extends Fake implements FirebaseApp {}

class _Crashlytics extends FirebaseCrashlyticsPlatform {
  _Crashlytics() : super(appInstance: _App());

  @override
  FirebaseCrashlyticsPlatform setInitialValues({
    required bool isCrashlyticsCollectionEnabled,
  }) => this;

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async =>
      _sent.add('crashlytics $enabled');

  @override
  Future<void> recordError({
    required String exception,
    required String information,
    required String? reason,
    bool fatal = false,
    String? buildId,
    List<String> loadingUnits = const [],
    List<Map<String, String>>? stackTraceElements,
  }) async => _sent.add('error $exception, fatal: $fatal');
}
