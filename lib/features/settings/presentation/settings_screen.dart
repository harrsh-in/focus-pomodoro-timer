import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/platform/privacy_policy.dart';
import '../../../core/platform/sound_ids.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_bar.dart';
import 'settings_controller.dart';
import 'widgets/choice_row.dart';
import 'widgets/sound_sheets.dart';
import 'widgets/stepper_row.dart';
import 'widgets/switch_row.dart';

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
        final settings = controller.settings;
        final update = controller.update;

        return ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.screenPadding,
            vertical: 20,
          ),
          children: [
            Semantics(
              header: true,
              child: Text('Settings', style: type.headingScreen),
            ),
            const SizedBox(height: 24),
            const SectionHeader('INTERVALS'),
            StepperRow(
              icon: Icons.timer_outlined,
              title: 'Focus Duration',
              value: settings.focusDuration.inMinutes,
              range: SettingsController.focusMinutes,
              unit: SettingUnit.minutes,
              onChanged: (value) => update(
                settings.copyWith(focusDuration: Duration(minutes: value)),
              ),
            ),
            StepperRow(
              icon: Icons.coffee_outlined,
              title: 'Short Break',
              value: settings.shortBreakDuration.inMinutes,
              range: SettingsController.shortBreakMinutes,
              unit: SettingUnit.minutes,
              onChanged: (value) => update(
                settings.copyWith(shortBreakDuration: Duration(minutes: value)),
              ),
            ),
            StepperRow(
              icon: Icons.weekend_outlined,
              title: 'Long Break',
              value: settings.longBreakDuration.inMinutes,
              range: SettingsController.longBreakMinutes,
              unit: SettingUnit.minutes,
              onChanged: (value) => update(
                settings.copyWith(longBreakDuration: Duration(minutes: value)),
              ),
            ),
            StepperRow(
              icon: Icons.repeat,
              title: 'Rounds per Cycle',
              value: settings.roundsBeforeLongBreak,
              range: SettingsController.rounds,
              unit: SettingUnit.rounds,
              onChanged: (value) =>
                  update(settings.copyWith(roundsBeforeLongBreak: value)),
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
            StepperRow(
              icon: Icons.flag_outlined,
              title: 'Daily Goal',
              value: settings.dailyGoal.inMinutes,
              range: SettingsController.dailyGoalMinutes,
              unit: SettingUnit.minutes,
              onChanged: (value) =>
                  update(settings.copyWith(dailyGoalMinutes: value)),
            ),
            const SizedBox(height: 24),
            const SectionHeader('AUTOMATION & DISPLAY'),
            SwitchRow(
              icon: Icons.play_circle_outline,
              title: 'Auto-start Breaks',
              value: settings.autoStartBreaks,
              onChanged: (value) =>
                  update(settings.copyWith(autoStartBreaks: value)),
            ),
            SwitchRow(
              icon: Icons.not_started_outlined,
              title: 'Auto-start Focus',
              value: settings.autoStartFocus,
              onChanged: (value) =>
                  update(settings.copyWith(autoStartFocus: value)),
            ),
            SwitchRow(
              icon: Icons.screen_lock_portrait_outlined,
              title: 'Keep Screen Awake',
              subtitle: 'While the timer runs',
              value: settings.keepScreenAwake,
              onChanged: (value) =>
                  update(settings.copyWith(keepScreenAwake: value)),
            ),
            const SizedBox(height: 24),
            const SectionHeader('FEEDBACK'),
            ChoiceRow(
              icon: Icons.notifications_outlined,
              title: 'Completion Chime',
              current: AudioService.chimes[settings.chimeId] ?? 'None',
              onTap: () => showChimeSheet(context, controller),
            ),
            SwitchRow(
              icon: Icons.vibration,
              title: 'Haptic Feedback',
              subtitle: 'On taps, and when a session ends',
              value: settings.hapticsEnabled,
              onChanged: (value) =>
                  update(settings.copyWith(hapticsEnabled: value)),
            ),
            Reveal(
              child: controller.alertsOnTime.value
                  ? null
                  : SwitchRow(
                      icon: Icons.alarm,
                      title: 'Alerts on Time',
                      subtitle: 'Off: end alerts can be late. Tap to allow',
                      value: false,
                      onChanged: (_) => controller.allowAlertsOnTime(),
                    ),
            ),
            const SizedBox(height: 24),
            const SectionHeader('FOCUS SOUND'),
            ChoiceRow(
              icon: Icons.headphones_outlined,
              title: 'Background Sound',
              current: AmbientService.sounds[settings.ambientId] ?? 'None',
              onTap: () => showAmbientSheet(context, controller),
            ),
            Reveal(
              child: settings.ambientId == noSoundId
                  ? null
                  : StepperRow(
                      icon: Icons.volume_up_outlined,
                      title: 'Sound Volume',
                      value: settings.ambientVolume,
                      range: SettingsController.ambientVolume,
                      unit: SettingUnit.percent,
                      onChanged: (value) =>
                          update(settings.copyWith(ambientVolume: value)),
                    ),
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
            SwitchRow(
              icon: Icons.shield_outlined,
              title: 'Share Usage Data',
              subtitle: 'Feature use and crash reports, sent to PostHog',
              value: controller.shareUsage.value ?? false,
              onChanged: controller.setShareUsage,
            ),
            const ChoiceRow(
              icon: Icons.policy_outlined,
              title: 'Privacy Policy',
              current: 'Open',
              onTap: openPrivacyPolicy,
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
