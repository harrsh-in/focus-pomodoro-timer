import 'package:material_ui/material_ui.dart';

import '../../../core/domain/timer_models.dart';
import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/analytics_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/platform/haptics.dart';
import '../../../core/platform/notification_service.dart';
import '../data/settings_repository.dart';

// Inclusive range with a step, in the unit of the setting.
typedef SettingRange = ({int min, int max, int step});

class SettingsController extends ChangeNotifier {
  SettingsController(
    this._repository,
    this._audio,
    this._ambient,
    this._notifications,
    this._analytics,
  ) : _settings = _repository.load(),
      themeMode = ValueNotifier(_repository.loadThemeMode()),
      shareUsage = ValueNotifier(_repository.loadShareUsage()) {
    setHaptics(isOn: _settings.hapticsEnabled);
    // The user may allow exact alarms in system Settings and come back.
    _lifecycle = AppLifecycleListener(onResume: refreshAlertsOnTime);
    refreshAlertsOnTime();
  }

  static const SettingRange focusMinutes = (min: 5, max: 90, step: 5);
  static const SettingRange shortBreakMinutes = (min: 1, max: 30, step: 1);
  static const SettingRange longBreakMinutes = (min: 5, max: 60, step: 5);
  static const SettingRange rounds = (min: 2, max: 8, step: 1);
  static const SettingRange dailyGoalMinutes = (
    min: TimerSettings.minDailyGoalMinutes,
    max: TimerSettings.maxDailyGoalMinutes,
    step: TimerSettings.dailyGoalStepMinutes,
  );
  static const SettingRange ambientVolume = (min: 10, max: 100, step: 10);

  final SettingsRepository _repository;
  final AudioService _audio;
  final AmbientService _ambient;
  final NotificationService _notifications;
  final AnalyticsService _analytics;
  late final AppLifecycleListener _lifecycle;
  TimerSettings _settings;
  bool _isDisposed = false;

  TimerSettings get settings => _settings;

  // Separate from [settings] so a theme change never reaches the timer.
  final ValueNotifier<ThemeMode> themeMode;

  // False when exact alarms are off, so end alerts can be late. Separate from [settings] for the same reason as [themeMode].
  final alertsOnTime = ValueNotifier(true);

  Future<void> refreshAlertsOnTime() async {
    final canAlert = await _notifications.canAlertOnTime();
    if (!_isDisposed) alertsOnTime.value = canAlert;
  }

  Future<void> allowAlertsOnTime() {
    _analytics.log('alerts_on_time_requested');
    return _notifications.allowAlertsOnTime();
  }

  // Usage data and crash reports. Null until the user is asked. Separate from [settings] for the same reason as [themeMode].
  final ValueNotifier<bool?> shareUsage;

  Future<void> setShareUsage(bool on) async {
    shareUsage.value = on;
    await _analytics.setEnabled(on);
    // Only a yes: a no must send nothing.
    if (on) _analytics.log('usage_sharing_enabled');
    await _repository.saveShareUsage(on);
  }

  Future<void> setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    _analytics.log('setting_changed', {'name': 'theme', 'value': mode.name});
    return _repository.saveThemeMode(mode);
  }

  // What usage data records for a setting: its name and the value as a number or a fixed id.
  static final _logged = <String, Object Function(TimerSettings)>{
    'focus_minutes': (settings) => settings.focusDuration.inMinutes,
    'short_break_minutes': (settings) => settings.shortBreakDuration.inMinutes,
    'long_break_minutes': (settings) => settings.longBreakDuration.inMinutes,
    'rounds': (settings) => settings.roundsBeforeLongBreak,
    // The raw value: the shown goal follows focus time and rounds until set.
    'daily_goal_minutes': (settings) => settings.dailyGoalMinutes ?? 0,
    'auto_start_breaks': (settings) => settings.autoStartBreaks,
    'auto_start_focus': (settings) => settings.autoStartFocus,
    'keep_screen_awake': (settings) => settings.keepScreenAwake,
    'haptics': (settings) => settings.hapticsEnabled,
    'chime': (settings) => settings.chimeId,
    'ambient_sound': (settings) => settings.ambientId,
    'ambient_volume': (settings) => settings.ambientVolume,
  };

  Future<void> update(TimerSettings next) {
    _logged.forEach((name, read) {
      if (read(_settings) != read(next)) {
        _analytics.log('setting_changed', {
          'name': name,
          'value': '${read(next)}',
        });
      }
    });
    _settings = next;
    setHaptics(isOn: next.hapticsEnabled);
    notifyListeners();
    return _repository.save(next);
  }

  // Selects a focus sound and plays a few seconds as a preview. During a running focus the timer switches to it at once, so no preview then.
  Future<void> selectAmbient(String soundId) async {
    await update(_settings.copyWith(ambientId: soundId));
    await _ambient.preview(soundId, _settings.ambientVolume);
  }

  // Selects a chime and plays it once as a preview.
  Future<void> selectChime(String chimeId) async {
    await update(_settings.copyWith(chimeId: chimeId));
    await _audio.playChime(chimeId);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _lifecycle.dispose();
    themeMode.dispose();
    alertsOnTime.dispose();
    shareUsage.dispose();
    super.dispose();
  }
}
