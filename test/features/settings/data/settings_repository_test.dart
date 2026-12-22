import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:pomodoro/features/settings/data/settings_repository.dart';
import 'package:pomodoro/features/timer/domain/timer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults when nothing is stored', () async {
    final repo = SettingsRepository(await SharedPreferences.getInstance());
    final s = repo.load();
    expect(s.focusDuration, const Duration(minutes: 25));
    expect(s.roundsBeforeLongBreak, 4);
    expect(s.keepScreenAwake, isTrue);
    expect(s.chimeId, 'soft_bell');
    expect(repo.loadThemeMode(), ThemeMode.system);
    // Until set, the goal is one cycle of focus.
    expect(s.ambientId, 'none');
    expect(s.ambientVolume, 50);
    expect(s.dailyGoalMinutes, isNull);
    expect(s.dailyGoal, const Duration(minutes: 100));
  });

  test('keeps a daily goal the user set', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = SettingsRepository(prefs);
    await repo.save(const TimerSettings(dailyGoalMinutes: 135));
    final s = repo.load();
    expect(s.dailyGoal, const Duration(minutes: 135));
    // A later focus change does not move a set goal.
    expect(
      s.copyWith(focusDuration: const Duration(minutes: 50)).dailyGoal,
      const Duration(minutes: 135),
    );
  });

  test('saves only the settings that changed', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = SettingsRepository(prefs);
    final before = repo.load();
    // Another writer changed the chime; saving something else must not undo it.
    await prefs.setString('settings.chime_id', 'woodblock');
    await repo.save(before.copyWith(hapticsEnabled: false));
    expect(prefs.getString('settings.chime_id'), 'woodblock');
    expect(prefs.getBool('settings.haptics_enabled'), isFalse);
  });

  test('round-trips the theme mode', () async {
    final repo = SettingsRepository(await SharedPreferences.getInstance());
    await repo.saveThemeMode(ThemeMode.dark);
    expect(repo.loadThemeMode(), ThemeMode.dark);
  });

  test('round-trips every field', () async {
    final prefs = await SharedPreferences.getInstance();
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
    await SettingsRepository(prefs).save(saved);

    final s = SettingsRepository(prefs).load();
    expect(s.focusDuration, saved.focusDuration);
    expect(s.shortBreakDuration, saved.shortBreakDuration);
    expect(s.longBreakDuration, saved.longBreakDuration);
    expect(s.roundsBeforeLongBreak, 6);
    expect(s.autoStartBreaks, isTrue);
    expect(s.autoStartFocus, isTrue);
    expect(s.keepScreenAwake, isFalse);
    expect(s.hapticsEnabled, isFalse);
    expect(s.chimeId, 'woodblock');
    expect(s.ambientId, 'forest');
    expect(s.ambientVolume, 30);
  });
}
