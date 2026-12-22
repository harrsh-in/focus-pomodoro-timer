import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../timer/domain/timer_models.dart';

/// Persists [TimerSettings] in shared preferences. Missing keys fall back to
/// the [TimerSettings] defaults.
class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  /// What is stored now, so [save] writes only what changed: each write
  /// rewrites the preferences file.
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
  static const _shareUsage = 'settings.share_usage';

  TimerSettings load() => _saved = _read();

  TimerSettings _read() {
    const d = TimerSettings();
    Duration minutes(String key, Duration fallback) =>
        Duration(minutes: _prefs.getInt(key) ?? fallback.inMinutes);
    return TimerSettings(
      focusDuration: minutes(_focusMinutes, d.focusDuration),
      shortBreakDuration: minutes(_shortBreakMinutes, d.shortBreakDuration),
      longBreakDuration: minutes(_longBreakMinutes, d.longBreakDuration),
      roundsBeforeLongBreak: _prefs.getInt(_rounds) ?? d.roundsBeforeLongBreak,
      autoStartBreaks: _prefs.getBool(_autoStartBreaks) ?? d.autoStartBreaks,
      autoStartFocus: _prefs.getBool(_autoStartFocus) ?? d.autoStartFocus,
      keepScreenAwake: _prefs.getBool(_keepScreenAwake) ?? d.keepScreenAwake,
      hapticsEnabled: _prefs.getBool(_hapticsEnabled) ?? d.hapticsEnabled,
      chimeId: _prefs.getString(_chimeId) ?? d.chimeId,
      dailyGoalMinutes: _prefs.getInt(_dailyGoalMinutes),
      ambientId: _prefs.getString(_ambientId) ?? d.ambientId,
      ambientVolume: _prefs.getInt(_ambientVolume) ?? d.ambientVolume,
    );
  }

  /// Kept apart from [TimerSettings]: the theme never affects the timer.
  ThemeMode loadThemeMode() =>
      ThemeMode.values.asNameMap()[_prefs.getString(_themeMode)] ??
      ThemeMode.system;

  Future<void> saveThemeMode(ThemeMode mode) =>
      _prefs.setString(_themeMode, mode.name);

  /// Anonymous usage data and crash reports. Null until the user is asked on
  /// first launch; nothing is sent until the answer is yes.
  bool? loadShareUsage() => _prefs.getBool(_shareUsage);

  Future<void> saveShareUsage(bool on) => _prefs.setBool(_shareUsage, on);

  Future<void> save(TimerSettings s) {
    final old = _saved;
    _saved = s;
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
      s.focusDuration.inMinutes,
      _prefs.setInt,
    );
    put(
      _shortBreakMinutes,
      old.shortBreakDuration.inMinutes,
      s.shortBreakDuration.inMinutes,
      _prefs.setInt,
    );
    put(
      _longBreakMinutes,
      old.longBreakDuration.inMinutes,
      s.longBreakDuration.inMinutes,
      _prefs.setInt,
    );
    put(
      _rounds,
      old.roundsBeforeLongBreak,
      s.roundsBeforeLongBreak,
      _prefs.setInt,
    );
    put(
      _autoStartBreaks,
      old.autoStartBreaks,
      s.autoStartBreaks,
      _prefs.setBool,
    );
    put(_autoStartFocus, old.autoStartFocus, s.autoStartFocus, _prefs.setBool);
    put(
      _keepScreenAwake,
      old.keepScreenAwake,
      s.keepScreenAwake,
      _prefs.setBool,
    );
    put(_hapticsEnabled, old.hapticsEnabled, s.hapticsEnabled, _prefs.setBool);
    put(_chimeId, old.chimeId, s.chimeId, _prefs.setString);
    put(_ambientId, old.ambientId, s.ambientId, _prefs.setString);
    put(_ambientVolume, old.ambientVolume, s.ambientVolume, _prefs.setInt);
    final goal = s.dailyGoalMinutes;
    if (goal != null && goal != old.dailyGoalMinutes) {
      writes.add(_prefs.setInt(_dailyGoalMinutes, goal));
    }
    return Future.wait(writes);
  }
}
