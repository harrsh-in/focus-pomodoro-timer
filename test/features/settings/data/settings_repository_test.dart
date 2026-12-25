import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults when nothing is stored', () async {
    final repository = SettingsRepository(
      await SharedPreferences.getInstance(),
    );
    final settings = repository.load();
    expect(settings.focusDuration, const Duration(minutes: 25));
    expect(settings.roundsBeforeLongBreak, 4);
    expect(settings.keepScreenAwake, isTrue);
    expect(settings.chimeId, 'soft_bell');
    expect(repository.loadThemeMode(), ThemeMode.system);
    // Until set, the goal is one cycle of focus.
    expect(settings.ambientId, 'none');
    expect(settings.ambientVolume, 50);
    expect(settings.dailyGoalMinutes, isNull);
    expect(settings.dailyGoal, const Duration(minutes: 100));
  });

  test('keeps a daily goal the user set', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = SettingsRepository(preferences);
    await repository.save(const TimerSettings(dailyGoalMinutes: 135));
    final settings = repository.load();
    expect(settings.dailyGoal, const Duration(minutes: 135));
    // A later focus change does not move a set goal.
    expect(
      settings.copyWith(focusDuration: const Duration(minutes: 50)).dailyGoal,
      const Duration(minutes: 135),
    );
  });

  test('saves only the settings that changed', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = SettingsRepository(preferences);
    final before = repository.load();
    // Another writer changed the chime; saving something else must not undo it.
    await preferences.setString('settings.chime_id', 'woodblock');
    await repository.save(before.copyWith(hapticsEnabled: false));
    expect(preferences.getString('settings.chime_id'), 'woodblock');
    expect(preferences.getBool('settings.haptics_enabled'), isFalse);
  });

  test('round-trips the theme mode', () async {
    final repository = SettingsRepository(
      await SharedPreferences.getInstance(),
    );
    await repository.saveThemeMode(ThemeMode.dark);
    expect(repository.loadThemeMode(), ThemeMode.dark);
  });

  test('round-trips every field', () async {
    final preferences = await SharedPreferences.getInstance();
    const saved = TimerSettings(
      focusDuration: Duration(minutes: 50),
      shortBreakDuration: Duration(minutes: 10),
      longBreakDuration: Duration(minutes: 30),
      roundsBeforeLongBreak: 6,
      autoStartBreaks: true,
      autoStartFocus: true,
      keepScreenAwake: false,
      hapticsEnabled: false,
      chimeId: 'woodblock',
      ambientId: 'forest',
      ambientVolume: 30,
    );
    await SettingsRepository(preferences).save(saved);

    final settings = SettingsRepository(preferences).load();
    expect(settings.focusDuration, saved.focusDuration);
    expect(settings.shortBreakDuration, saved.shortBreakDuration);
    expect(settings.longBreakDuration, saved.longBreakDuration);
    expect(settings.roundsBeforeLongBreak, 6);
    expect(settings.autoStartBreaks, isTrue);
    expect(settings.autoStartFocus, isTrue);
    expect(settings.keepScreenAwake, isFalse);
    expect(settings.hapticsEnabled, isFalse);
    expect(settings.chimeId, 'woodblock');
    expect(settings.ambientId, 'forest');
    expect(settings.ambientVolume, 30);
  });
}
