import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/sound_ids.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_bar.dart';
import 'settings_controller.dart';
import 'widgets/setting_rows.dart';
import 'widgets/sound_sheets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.alertsOnTime,
        controller.shareUsage,
      ]),
      builder: (context, _) {
        final s = controller.settings;
        final update = controller.update;

        return ListView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          children: [
            Semantics(
              header: true,
              child: Text('Settings', style: type.headingScreen),
            ),
            const SizedBox(height: 24),
            const SectionHeader('INTERVALS'),
            SettingsGroup(
              children: [
                StepperRow(
                  title: 'Focus Duration',
                  value: s.focusDuration.inMinutes,
                  range: SettingsController.focusMinutes,
                  unit: SettingUnit.minutes,
                  onChanged: (v) =>
                      update(s.copyWith(focusDuration: Duration(minutes: v))),
                ),
                StepperRow(
                  title: 'Short Break',
                  value: s.shortBreakDuration.inMinutes,
                  range: SettingsController.shortBreakMinutes,
                  unit: SettingUnit.minutes,
                  onChanged: (v) => update(
                    s.copyWith(shortBreakDuration: Duration(minutes: v)),
                  ),
                ),
                StepperRow(
                  title: 'Long Break',
                  value: s.longBreakDuration.inMinutes,
                  range: SettingsController.longBreakMinutes,
                  unit: SettingUnit.minutes,
                  onChanged: (v) => update(
                    s.copyWith(longBreakDuration: Duration(minutes: v)),
                  ),
                ),
                StepperRow(
                  title: 'Rounds per Cycle',
                  value: s.roundsBeforeLongBreak,
                  range: SettingsController.rounds,
                  unit: SettingUnit.rounds,
                  onChanged: (v) =>
                      update(s.copyWith(roundsBeforeLongBreak: v)),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Changes apply from the next interval.',
                style: type.bodySecondary,
              ),
            ),
            const SizedBox(height: 24),
            const SectionHeader('DAILY GOAL'),
            SettingsGroup(
              children: [
                StepperRow(
                  title: 'Daily Goal',
                  value: s.dailyGoal.inMinutes,
                  range: SettingsController.dailyGoalMinutes,
                  unit: SettingUnit.minutes,
                  onChanged: (v) => update(s.copyWith(dailyGoalMinutes: v)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('AUTOMATION & DISPLAY'),
            SettingsGroup(
              children: [
                SwitchRow(
                  title: 'Auto-start Breaks',
                  value: s.autoStartBreaks,
                  onChanged: (v) => update(s.copyWith(autoStartBreaks: v)),
                ),
                SwitchRow(
                  title: 'Auto-start Focus',
                  value: s.autoStartFocus,
                  onChanged: (v) => update(s.copyWith(autoStartFocus: v)),
                ),
                SwitchRow(
                  title: 'Keep Screen Awake',
                  subtitle: 'While the timer runs',
                  value: s.keepScreenAwake,
                  onChanged: (v) => update(s.copyWith(keepScreenAwake: v)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('FEEDBACK'),
            SettingsGroup(
              children: [
                ChoiceRow(
                  title: 'Completion Chime',
                  current: AudioService.chimes[s.chimeId] ?? 'None',
                  onTap: () => showChimeSheet(context, controller),
                ),
                SwitchRow(
                  title: 'Haptic Feedback',
                  subtitle: 'Vibrate when a session ends',
                  value: s.hapticsEnabled,
                  onChanged: (v) => update(s.copyWith(hapticsEnabled: v)),
                ),
                if (!controller.alertsOnTime.value)
                  SwitchRow(
                    title: 'Alerts on Time',
                    subtitle: 'Off: end alerts can be late. Tap to allow',
                    value: false,
                    onChanged: (_) => controller.allowAlertsOnTime(),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('FOCUS SOUND'),
            SettingsGroup(
              children: [
                ChoiceRow(
                  title: 'Background Sound',
                  current: AmbientService.sounds[s.ambientId] ?? 'None',
                  onTap: () => showAmbientSheet(context, controller),
                ),
                if (s.ambientId != noSoundId)
                  StepperRow(
                    title: 'Sound Volume',
                    value: s.ambientVolume,
                    range: SettingsController.ambientVolume,
                    unit: SettingUnit.percent,
                    onChanged: (v) => update(s.copyWith(ambientVolume: v)),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('APPEARANCE'),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: controller.themeMode,
              builder: (context, mode, _) => SegmentedBar<ThemeMode>(
                items: _themeItems,
                selected: mode,
                onSelected: controller.setThemeMode,
              ),
            ),
            const SizedBox(height: 24),
            const SectionHeader('PRIVACY'),
            SettingsGroup(
              children: [
                SwitchRow(
                  title: 'Share Anonymous Usage Data',
                  subtitle: 'Feature use and crash reports. No personal data',
                  value: controller.shareUsage.value ?? false,
                  onChanged: controller.setShareUsage,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

const _themeItems = [
  SegmentedBarItem(
    value: ThemeMode.dark,
    label: 'Dark',
    icon: Icons.dark_mode_outlined,
    semanticLabel: 'Dark theme',
  ),
  SegmentedBarItem(
    value: ThemeMode.light,
    label: 'Light',
    icon: Icons.light_mode_outlined,
    semanticLabel: 'Light theme',
  ),
  SegmentedBarItem(
    value: ThemeMode.system,
    label: 'System',
    icon: Icons.desktop_windows_outlined,
    semanticLabel: 'System theme',
  ),
];
