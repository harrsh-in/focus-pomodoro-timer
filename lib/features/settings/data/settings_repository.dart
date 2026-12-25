import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/domain/timer_models.dart';

// Persists [TimerSettings] in shared preferences. Missing keys fall back to the [TimerSettings] defaults.
class SettingsRepository {
  SettingsRepository(this._preferences);

  final SharedPreferences _preferences;

  // What is stored now, so [save] writes only what changed: each write rewrites the preferences file.
  late TimerSettings _saved = _read();

  static const _focusMinutes = 'settings.focus_minutes';
  static const _shortBreakMinutes = 'settings.short_break_minutes';
  static const _longBreakMinutes = 'settings.long_break_minutes';
  static const _rounds = 'settings.rounds_before_long_break';
  static const _autoStartBreaks = 'settings.auto_start_breaks';
  static const _autoStartFocus = 'settings.auto_start_focus';
  static const _keepScreenAwake = 'settings.keep_screen_awake';
  static const _hapticsEnabled = 'settings.haptics_enabled';
  static const _chimeId = 'settings.chime_id';
  static const _themeMode = 'settings.theme_mode';
  static const _dailyGoalMinutes = 'settings.daily_goal_minutes';
  static const _ambientId = 'settings.ambient_id';
  static const _ambientVolume = 'settings.ambient_volume';
  // A yes given while Firebase received the data does not count for PostHog, so the answer has its own key and everyone is asked again.
  static const _shareUsage = 'settings.share_usage_posthog';

  TimerSettings load() => _saved = _read();

  TimerSettings _read() {
    const defaults = TimerSettings();
    Duration minutes(String key, Duration fallback) =>
        Duration(minutes: _preferences.getInt(key) ?? fallback.inMinutes);
    return TimerSettings(
      focusDuration: minutes(_focusMinutes, defaults.focusDuration),
      shortBreakDuration: minutes(
        _shortBreakMinutes,
        defaults.shortBreakDuration,
      ),
      longBreakDuration: minutes(_longBreakMinutes, defaults.longBreakDuration),
      roundsBeforeLongBreak:
          _preferences.getInt(_rounds) ?? defaults.roundsBeforeLongBreak,
      autoStartBreaks:
          _preferences.getBool(_autoStartBreaks) ?? defaults.autoStartBreaks,
      autoStartFocus:
          _preferences.getBool(_autoStartFocus) ?? defaults.autoStartFocus,
      keepScreenAwake:
          _preferences.getBool(_keepScreenAwake) ?? defaults.keepScreenAwake,
      hapticsEnabled:
          _preferences.getBool(_hapticsEnabled) ?? defaults.hapticsEnabled,
      chimeId: _preferences.getString(_chimeId) ?? defaults.chimeId,
      dailyGoalMinutes: _preferences.getInt(_dailyGoalMinutes),
      ambientId: _preferences.getString(_ambientId) ?? defaults.ambientId,
      ambientVolume:
          _preferences.getInt(_ambientVolume) ?? defaults.ambientVolume,
    );
  }

  // Kept apart from [TimerSettings]: the theme never affects the timer.
  ThemeMode loadThemeMode() =>
      ThemeMode.values.asNameMap()[_preferences.getString(_themeMode)] ??
      ThemeMode.system;

  Future<void> saveThemeMode(ThemeMode mode) =>
      _preferences.setString(_themeMode, mode.name);

  // Anonymous usage data and crash reports. Null until the user is asked on first launch; nothing is sent until the answer is yes.
  bool? loadShareUsage() => _preferences.getBool(_shareUsage);

  Future<void> saveShareUsage(bool on) => _preferences.setBool(_shareUsage, on);

  Future<void> save(TimerSettings settings) {
    final old = _saved;
    _saved = settings;
    final writes = <Future<bool>>[];
    void put<T>(
      String key,
      T before,
      T after,
      Future<bool> Function(String, T) write,
    ) {
      if (before != after) writes.add(write(key, after));
    }

    put(
      _focusMinutes,
      old.focusDuration.inMinutes,
      settings.focusDuration.inMinutes,
      _preferences.setInt,
    );
    put(
      _shortBreakMinutes,
      old.shortBreakDuration.inMinutes,
      settings.shortBreakDuration.inMinutes,
      _preferences.setInt,
    );
    put(
      _longBreakMinutes,
      old.longBreakDuration.inMinutes,
      settings.longBreakDuration.inMinutes,
      _preferences.setInt,
    );
    put(
      _rounds,
      old.roundsBeforeLongBreak,
      settings.roundsBeforeLongBreak,
      _preferences.setInt,
    );
    put(
      _autoStartBreaks,
      old.autoStartBreaks,
      settings.autoStartBreaks,
      _preferences.setBool,
    );
    put(
      _autoStartFocus,
      old.autoStartFocus,
      settings.autoStartFocus,
      _preferences.setBool,
    );
    put(
      _keepScreenAwake,
      old.keepScreenAwake,
      settings.keepScreenAwake,
      _preferences.setBool,
    );
    put(
      _hapticsEnabled,
      old.hapticsEnabled,
      settings.hapticsEnabled,
      _preferences.setBool,
    );
    put(_chimeId, old.chimeId, settings.chimeId, _preferences.setString);
    put(_ambientId, old.ambientId, settings.ambientId, _preferences.setString);
    put(
      _ambientVolume,
      old.ambientVolume,
      settings.ambientVolume,
      _preferences.setInt,
    );
    final goal = settings.dailyGoalMinutes;
    if (goal != null && goal != old.dailyGoalMinutes) {
      writes.add(_preferences.setInt(_dailyGoalMinutes, goal));
    }
    return Future.wait(writes);
  }
}
