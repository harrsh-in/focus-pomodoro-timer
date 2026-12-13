import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Schedules the single "interval finished" notification.
class NotificationService {
  NotificationService(this._prefs, {FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _completionId = 1;
  static const _permissionAskedKey = 'notification_permission_asked';
  static const _channel = AndroidNotificationChannel(
    'timer_complete',
    'Timer alerts',
    description: 'Alerts when a focus session or break ends',
    importance: Importance.high,
  );

  final SharedPreferences _prefs;
  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_timer'),
      ),
    );
    await _android?.createNotificationChannel(_channel);
  }

  /// Shows the system permission prompt the first time only; later calls
  /// are no-ops so a denial is never nagged.
  Future<void> requestPermissionOnce() async {
    if (_prefs.getBool(_permissionAskedKey) ?? false) return;
    await _prefs.setBool(_permissionAskedKey, true);
    await _android?.requestNotificationsPermission();
  }

  Future<void> scheduleCompletion({
    required int atEpochMs,
    required String title,
    required String body,
  }) async {
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: _completionId,
      // An absolute instant: UTC avoids loading the timezone database.
      scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(
        tz.UTC,
        atEpochMs,
      ),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
        ),
      ),
      // OEM battery layers (seen on OxygenOS) widen exactAllowWhileIdle
      // alarms by ~15 minutes; alarm-clock alarms are never deferred.
      androidScheduleMode: canBeExact
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  /// Cancels a pending alarm and removes it from the shade if already shown.
  Future<void> cancelCompletion() => _plugin.cancel(id: _completionId);
}
