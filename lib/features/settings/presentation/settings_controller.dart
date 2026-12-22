import 'package:material_ui/material_ui.dart';

import '../../../core/platform/audio_service.dart';
import '../../timer/domain/timer_models.dart';
import '../data/settings_repository.dart';

/// Inclusive range with a step, in the unit of the setting.
typedef SettingRange = ({int min, int max, int step});

class SettingsController extends ChangeNotifier {
  SettingsController(this._repository, this._audio)
    : _settings = _repository.load(),
      themeMode = ValueNotifier(_repository.loadThemeMode());

  static const SettingRange focusMinutes = (min: 5, max: 90, step: 5);
  static const SettingRange shortBreakMinutes = (min: 1, max: 30, step: 1);
  static const SettingRange longBreakMinutes = (min: 5, max: 60, step: 5);
  static const SettingRange rounds = (min: 2, max: 8, step: 1);
  static const SettingRange dailyGoalMinutes = (min: 15, max: 480, step: 15);

  final SettingsRepository _repository;
  final AudioService _audio;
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

  /// Selects a chime and plays it once as a preview.
  Future<void> selectChime(String chimeId) async {
    await update(_settings.copyWith(chimeId: chimeId));
    await _audio.playChime(chimeId);
  }
}
