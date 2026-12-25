import 'package:pomodoro/core/platform/ambient_service.dart';
import 'package:pomodoro/core/platform/analytics_service.dart';
import 'package:pomodoro/core/platform/audio_service.dart';
import 'package:pomodoro/core/platform/notification_service.dart';
import 'package:pomodoro/core/platform/timer_widget_service.dart';
import 'package:pomodoro/core/platform/wakelock_service.dart';

class FakeNotificationService implements NotificationService {
  bool notificationsEnabled = true;
  final shown = <String>[];
  int permissionRequests = 0;
  @override
  bool permissionAsked = true;
  bool alertsOnTime = true;
  int allowAlertsRequests = 0;
  bool exactAlarms = true;
  bool scheduleFails = false;
  int? scheduledAtMs;
  String? scheduledTitle;
  String? scheduledChimeId;
  int completionCancels = 0;
  int? chainedAtMs;
  String? chainedTitle;
  String? progressTitle;
  int? progressEndsAtMs;
  int? progressRemainingMs;
  int progressPosts = 0;

  @override
  Future<void> init() async {}

  @override
  Future<void> requestPermissionOnce() async => permissionRequests++;

  @override
  Future<bool> canAlertOnTime() async => alertsOnTime;

  @override
  Future<void> allowAlertsOnTime() async => allowAlertsRequests++;

  @override
  Future<bool> scheduleCompletion({
    required int atEpochMs,
    required String title,
    required String body,
    required String chimeId,
    required bool vibrate,
    bool chained = false,
  }) async {
    if (scheduleFails) throw StateError('no alarm');
    if (chained) {
      chainedAtMs = atEpochMs;
      chainedTitle = title;
    } else {
      scheduledAtMs = atEpochMs;
      scheduledTitle = title;
      scheduledChimeId = chimeId;
    }
    return exactAlarms;
  }

  @override
  Future<bool> showCompletion({
    required String title,
    required String body,
    required String chimeId,
    required bool vibrate,
  }) async {
    if (notificationsEnabled) shown.add(title);
    return notificationsEnabled;
  }

  @override
  Future<void> cancelCompletion() async {
    completionCancels++;
    await cancelAlarms();
  }

  @override
  Future<void> cancelAlarms() async {
    scheduledAtMs = null;
    scheduledTitle = null;
    scheduledChimeId = null;
    await cancelChained();
  }

  @override
  Future<void> cancelChained() async {
    chainedAtMs = null;
    chainedTitle = null;
  }

  @override
  Future<void> showProgress({
    required String title,
    int? endsAtEpochMs,
    int? remainingMs,
  }) async {
    progressPosts++;
    progressTitle = title;
    progressEndsAtMs = endsAtEpochMs;
    progressRemainingMs = remainingMs;
  }

  @override
  Future<void> cancelProgress() async {
    progressTitle = null;
    progressEndsAtMs = null;
    progressRemainingMs = null;
  }
}

class FakeAudioService implements AudioService {
  final played = <String>[];

  @override
  Future<void> playChime(String chimeId) async => played.add(chimeId);

  @override
  Future<void> dispose() async {}
}

class FakeAmbientService implements AmbientService {
  // Every sync as (sound, volume, ends at); the last one is the state.
  final syncs = <(String?, int, int?)>[];
  final previews = <String>[];

  (String?, int, int?)? get last => syncs.isEmpty ? null : syncs.last;

  @override
  Future<void> sync({
    required String? soundId,
    required int volume,
    required int? endsAtEpochMs,
    required String title,
  }) async => syncs.add((soundId, volume, endsAtEpochMs));

  @override
  Future<void> preview(String soundId, int volume) async =>
      previews.add(soundId);
}

class FakeTimerWidgetService implements TimerWidgetService {
  // Every update as (status, ends at, remaining); the last one is the state.
  final updates = <(String, int?, int?)>[];

  (String, int?, int?)? get last => updates.isEmpty ? null : updates.last;

  @override
  Future<void> update({
    required String status,
    required String title,
    required int? endsAtEpochMs,
    required int? remainingMs,
    required bool isBreak,
  }) async => updates.add((status, endsAtEpochMs, remainingMs));

  @override
  Future<void> setTheme(String mode) async {}

  @override
  void onAction(Future<bool> Function(String action, int atMs) handler) {}

  @override
  Future<void> done({required bool handled}) async {}
}

class FakeAnalyticsService implements AnalyticsService {
  // Every event as its name, then its parameters when it has any.
  final events = <String>[];
  bool? enabled;

  @override
  Future<void> init({required bool enabled}) async => this.enabled = enabled;

  @override
  Future<void> setEnabled(bool enabled) async => this.enabled = enabled;

  @override
  void log(String name, [Map<String, Object>? parameters]) =>
      events.add(parameters == null ? name : '$name $parameters');

  @override
  void logScreen(String name) => events.add('screen $name');

  @override
  Future<void> flush() async {}
}

class FakeWakelockService implements WakelockService {
  bool enabled = false;

  @override
  Future<void> setEnabled(bool enabled) async => this.enabled = enabled;
}
