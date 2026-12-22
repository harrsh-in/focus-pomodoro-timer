import 'package:pomodoro/core/platform/ambient_service.dart';
import 'package:pomodoro/core/platform/audio_service.dart';
import 'package:pomodoro/core/platform/notification_service.dart';
import 'package:pomodoro/core/platform/wakelock_service.dart';

class FakeNotificationService implements NotificationService {
  bool notificationsEnabled = true;
  final shown = <String>[];
  int permissionRequests = 0;
  bool alertsOnTime = true;
  int allowAlertsRequests = 0;
  bool exactAlarms = true;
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
  /// Every sync as (sound, volume, ends at); the last one is the state.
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

class FakeWakelockService implements WakelockService {
  bool enabled = false;

  @override
  Future<void> setEnabled(bool enabled) async => this.enabled = enabled;
}
