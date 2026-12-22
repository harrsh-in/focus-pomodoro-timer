import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'audio_service.dart';
import 'sound_ids.dart';

/// Schedules the "interval finished" notification (and a second one for the
/// interval that auto-start runs next) and keeps the
/// ongoing "interval in progress" notification in the shade.
class NotificationService {
  NotificationService(this._prefs, {FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  // Notification ids. The native progress notification owns 2
  // (ProgressNotification.kt); a cancel or post with the same id would
  // replace it, so the alarms must stay off it.
  static const completionId = 1;
  static const progressId = 2;
  static const chainedId = 3;
  // The native side owns the "ongoing_timer" notification channel, outside
  // [_channelPrefix] so _useOnlyChannel never deletes it.
  static const _progressChannel = MethodChannel(
    'com.harrsh.pomodoroapp/progress_notification',
  );
  static const _permissionAskedKey = 'notification_permission_asked';
  static const _channelPrefix = 'timer_';

  final SharedPreferences _prefs;
  final FlutterLocalNotificationsPlugin _plugin;
  String? _channelId;
  Future<void>? _channelSetup;
  Future<void> _calls = Future.value();

  /// Runs plugin calls for ids 1 and 3 one at a time, in call order. Each
  /// takes several platform round trips, so otherwise a cancel could land
  /// after a later schedule for the same id.
  Future<T> _inOrder<T>(Future<T> Function() call) {
    final result = _calls.then((_) => call());
    _calls = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Android fixes a channel's sound and vibration once it exists, so each
  /// chime/vibration combination gets its own channel. The sound is the same
  /// file the app plays in the foreground (res/raw copy of assets/sounds).
  static AndroidNotificationChannel channelFor({
    required String chimeId,
    required bool vibrate,
  }) {
    final hasSound =
        chimeId != noSoundId && AudioService.chimes.containsKey(chimeId);
    final soundKey = hasSound ? chimeId : noSoundId;
    return AndroidNotificationChannel(
      '$_channelPrefix${soundKey}_${vibrate ? 'vibrate' : 'silent'}',
      'Timer alerts',
      description: 'Alerts when a focus session or break ends',
      importance: Importance.high,
      playSound: hasSound,
      sound: hasSound ? RawResourceAndroidNotificationSound(chimeId) : null,
      enableVibration: vibrate,
    );
  }

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_timer'),
      ),
    );
  }

  /// True once the permission prompts were shown. Only an Activity can show
  /// them, so a start from the widget needs this first.
  bool get permissionAsked => _prefs.getBool(_permissionAskedKey) ?? false;

  /// Shows the system permission prompts the first time only; later calls
  /// are no-ops so a denial is never nagged.
  Future<void> requestPermissionOnce() async {
    if (permissionAsked) return;
    final android = _android;
    if (android == null) return;
    final notificationsAllowed =
        await android.requestNotificationsPermission() ?? false;
    // Marked after the answer, so an app killed during the prompt asks again.
    // Before the exact-alarm request, which leaves the app for Settings.
    await _prefs.setBool(_permissionAskedKey, true);
    // SCHEDULE_EXACT_ALARM is not pre-granted on API 34+, and inexact alarms
    // can fire minutes late. Only worth asking when the alert can be shown.
    if (notificationsAllowed &&
        !(await android.canScheduleExactNotifications() ?? false)) {
      await android.requestExactAlarmsPermission();
    }
  }

  /// False when "Alarms & reminders" is off, so end alerts can be an hour late.
  Future<bool> canAlertOnTime() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  /// Opens the system screen where the user allows exact alarms.
  Future<void> allowAlertsOnTime() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// Posts the completion notification now, for completions seen while the
  /// app is open. Returns false when notifications or the "Timer alerts"
  /// channel are blocked, so the caller can fall back to an in-app chime.
  Future<bool> showCompletion({
    required String title,
    required String body,
    required String chimeId,
    required bool vibrate,
  }) => _inOrder(() async {
    final android = _android;
    if (android == null ||
        !(await android.areNotificationsEnabled() ?? false)) {
      return false;
    }
    final details = await _details(chimeId: chimeId, vibrate: vibrate);
    final channelId = details.android!.channelId;
    final channels = await android.getNotificationChannels() ?? const [];
    if (channels.any(
      (c) => c.id == channelId && c.importance == Importance.none,
    )) {
      return false;
    }
    await _plugin.show(
      id: completionId,
      title: title,
      body: body,
      notificationDetails: details,
    );
    return true;
  });

  /// Schedules the alarm for the running interval, or with [chained] the
  /// one for the interval that auto-start runs right after it. Returns true
  /// when the alarm is exact.
  Future<bool> scheduleCompletion({
    required int atEpochMs,
    required String title,
    required String body,
    required String chimeId,
    required bool vibrate,
    bool chained = false,
  }) => _inOrder(() async {
    final details = await _details(chimeId: chimeId, vibrate: vibrate);
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: chained ? chainedId : completionId,
      // An absolute instant: UTC avoids loading the timezone database.
      scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(
        tz.UTC,
        atEpochMs,
      ),
      notificationDetails: details,
      // OEM battery layers (seen on OxygenOS) widen exactAllowWhileIdle
      // alarms by ~15 minutes; alarm-clock alarms are never deferred.
      androidScheduleMode: canBeExact
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
    return canBeExact;
  });

  Future<NotificationDetails> _details({
    required String chimeId,
    required bool vibrate,
  }) async {
    final channel = channelFor(chimeId: chimeId, vibrate: vibrate);
    await _useOnlyChannel(channel);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        // Session type and next step only: nothing private on the lock screen.
        visibility: NotificationVisibility.public,
        playSound: channel.playSound,
        sound: channel.sound,
        enableVibration: channel.enableVibration,
      ),
    );
  }

  /// Cancels pending alarms and removes them from the shade if already shown.
  Future<void> cancelCompletion() => _inOrder(() async {
    await _plugin.cancel(id: completionId);
    await _plugin.cancel(id: chainedId);
  });

  /// Cancels pending alarms but leaves a shown completion in the shade.
  /// Ids 1 and 3 are the app's only scheduled notifications.
  Future<void> cancelAlarms() =>
      _inOrder(_plugin.cancelAllPendingNotifications);

  /// Cancels only the second alarm, for the auto-started interval.
  Future<void> cancelChained() => _inOrder(() => _plugin.cancel(id: chainedId));

  /// Shows or replaces the ongoing in-progress notification, drawn natively
  /// (ProgressNotification.kt) so the countdown is large and ticks without
  /// the app. A running interval passes [endsAtEpochMs]; a paused one passes
  /// [remainingMs].
  Future<void> showProgress({
    required String title,
    int? endsAtEpochMs,
    int? remainingMs,
  }) => _progressChannel.invokeMethod<void>('show', {
    'title': title,
    'endsAtEpochMs': endsAtEpochMs,
    'remainingMs': remainingMs,
  });

  Future<void> cancelProgress() =>
      _progressChannel.invokeMethod<void>('cancel');

  /// Creates [channel] and deletes other timer channels, so system settings
  /// only ever list the one matching the current chime. Callers at the same
  /// time share one setup.
  Future<void> _useOnlyChannel(AndroidNotificationChannel channel) async {
    final android = _android;
    if (android == null) return;
    if (_channelId != channel.id) {
      _channelId = channel.id;
      _channelSetup = _setUpChannel(android, channel);
    }
    try {
      await _channelSetup;
    } catch (_) {
      _channelId = null; // try again next time
      rethrow;
    }
  }

  Future<void> _setUpChannel(
    AndroidFlutterLocalNotificationsPlugin android,
    AndroidNotificationChannel channel,
  ) async {
    await android.createNotificationChannel(channel);
    final existing = await android.getNotificationChannels() ?? const [];
    for (final other in existing) {
      if (other.id.startsWith(_channelPrefix) && other.id != channel.id) {
        await android.deleteNotificationChannel(channelId: other.id);
      }
    }
  }
}
