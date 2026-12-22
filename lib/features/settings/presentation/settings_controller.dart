import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../timer/domain/timer_models.dart';
import '../data/settings_repository.dart';

/// Inclusive range with a step, in the unit of the setting.
typedef SettingRange = ({int min, int max, int step});

class SettingsController extends ChangeNotifier {
  SettingsController(this._repository, this._audio, this._ambient)
    : _settings = _repository.load(),
      themeMode = ValueNotifier(_repository.loadThemeMode());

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
  TimerSettings _settings;

  TimerSettings get settings => _settings;

  /// Separate from [settings] so a theme change never reaches the timer.
  final ValueNotifier<ThemeMode> themeMode;

  Future<void> setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    return _repository.saveThemeMode(mode);
  }

  Future<void> update(TimerSettings next) {
    _settings = next;
    notifyListeners();
    return _repository.save(next);
  }

  /// Selects a focus sound and plays a few seconds as a preview. During a
  /// running focus the timer switches to it at once, so no preview then.
  Future<void> selectAmbient(String soundId) async {
    await update(_settings.copyWith(ambientId: soundId));
    await _ambient.preview(soundId, _settings.ambientVolume);
  }

  /// Selects a chime and plays it once as a preview.
  Future<void> selectChime(String chimeId) async {
    await update(_settings.copyWith(chimeId: chimeId));
    await _audio.playChime(chimeId);
  }
}
