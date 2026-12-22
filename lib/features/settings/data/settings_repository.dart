import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../timer/domain/timer_models.dart';

/// Persists [TimerSettings] in shared preferences. Missing keys fall back to
/// the [TimerSettings] defaults.
class SettingsRepository {
  final SharedPreferences _prefs;

  const SettingsRepository(this._prefs);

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

  TimerSettings load() {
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

  Future<void> save(TimerSettings s) async {
    await Future.wait([
      _prefs.setInt(_focusMinutes, s.focusDuration.inMinutes),
      _prefs.setInt(_shortBreakMinutes, s.shortBreakDuration.inMinutes),
      _prefs.setInt(_longBreakMinutes, s.longBreakDuration.inMinutes),
      _prefs.setInt(_rounds, s.roundsBeforeLongBreak),
      _prefs.setBool(_autoStartBreaks, s.autoStartBreaks),
      _prefs.setBool(_autoStartFocus, s.autoStartFocus),
      _prefs.setBool(_keepScreenAwake, s.keepScreenAwake),
      _prefs.setBool(_hapticsEnabled, s.hapticsEnabled),
      _prefs.setString(_chimeId, s.chimeId),
      if (s.dailyGoalMinutes != null)
        _prefs.setInt(_dailyGoalMinutes, s.dailyGoalMinutes!),
      _prefs.setString(_ambientId, s.ambientId),
      _prefs.setInt(_ambientVolume, s.ambientVolume),
    ]);
  }
}
