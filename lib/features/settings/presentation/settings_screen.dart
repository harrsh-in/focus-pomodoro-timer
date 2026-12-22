import 'package:material_ui/material_ui.dart';

import '../../../core/platform/audio_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_bar.dart';
import 'settings_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return ListenableBuilder(
      listenable: controller,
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
            _Group(
              children: [
                _StepperRow(
                  title: 'Focus Duration',
                  value: s.focusDuration.inMinutes,
                  range: SettingsController.focusMinutes,
                  unit: _Unit.minutes,
                  onChanged: (v) =>
                      update(s.copyWith(focusDuration: Duration(minutes: v))),
                ),
                _StepperRow(
                  title: 'Short Break',
                  value: s.shortBreakDuration.inMinutes,
                  range: SettingsController.shortBreakMinutes,
                  unit: _Unit.minutes,
                  onChanged: (v) => update(
                    s.copyWith(shortBreakDuration: Duration(minutes: v)),
                  ),
                ),
                _StepperRow(
                  title: 'Long Break',
                  value: s.longBreakDuration.inMinutes,
                  range: SettingsController.longBreakMinutes,
                  unit: _Unit.minutes,
                  onChanged: (v) => update(
                    s.copyWith(longBreakDuration: Duration(minutes: v)),
                  ),
                ),
                _StepperRow(
                  title: 'Rounds per Cycle',
                  value: s.roundsBeforeLongBreak,
                  range: SettingsController.rounds,
                  unit: _Unit.rounds,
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
            _Group(
              children: [
                _StepperRow(
                  title: 'Daily Goal',
                  value: s.dailyGoal.inMinutes.clamp(
                    SettingsController.dailyGoalMinutes.min,
                    SettingsController.dailyGoalMinutes.max,
                  ),
                  range: SettingsController.dailyGoalMinutes,
                  unit: _Unit.minutes,
                  onChanged: (v) => update(s.copyWith(dailyGoalMinutes: v)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('AUTOMATION & DISPLAY'),
            _Group(
              children: [
                _SwitchRow(
                  title: 'Auto-start Breaks',
                  value: s.autoStartBreaks,
                  onChanged: (v) => update(s.copyWith(autoStartBreaks: v)),
                ),
                _SwitchRow(
                  title: 'Auto-start Focus',
                  value: s.autoStartFocus,
                  onChanged: (v) => update(s.copyWith(autoStartFocus: v)),
                ),
                _SwitchRow(
                  title: 'Keep Screen Awake',
                  subtitle: 'While the timer runs',
                  value: s.keepScreenAwake,
                  onChanged: (v) => update(s.copyWith(keepScreenAwake: v)),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeader('FEEDBACK'),
            _Group(
              children: [
                _ChimeRow(controller: controller),
                _SwitchRow(
                  title: 'Haptic Feedback',
                  subtitle: 'Vibrate when a session ends',
                  value: s.hapticsEnabled,
                  onChanged: (v) => update(s.copyWith(hapticsEnabled: v)),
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
          ],
        );
      },
    );
  }
}

enum _Unit { minutes, rounds }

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

/// Card with hairline dividers between rows.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: colors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.title,
    required this.value,
    required this.range,
    required this.unit,
    required this.onChanged,
  });

  final String title;
  final int value;
  final SettingRange range;
  final _Unit unit;
  final ValueChanged<int> onChanged;

  String _display(int v) => switch (unit) {
    _Unit.minutes => formatDuration(Duration(minutes: v)),
    _Unit.rounds => '$v',
  };

  String _spoken(int v) => switch (unit) {
    _Unit.minutes => spokenDuration(Duration(minutes: v)),
    _Unit.rounds => '$v rounds',
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final lower = value - range.step;
    final higher = value + range.step;
    final canDecrease = lower >= range.min;
    final canIncrease = higher <= range.max;

    // Exposed to TalkBack as one adjustable control (swipe up/down); the
    // visible buttons stay for touch.
    return Semantics(
      label: title,
      value: _spoken(value),
      increasedValue: canIncrease ? _spoken(higher) : null,
      decreasedValue: canDecrease ? _spoken(lower) : null,
      onIncrease: canIncrease ? () => onChanged(higher) : null,
      onDecrease: canDecrease ? () => onChanged(lower) : null,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: [
              Expanded(child: Text(title, style: type.bodyPrimary)),
              IconButton(
                onPressed: canDecrease ? () => onChanged(lower) : null,
                tooltip: 'Decrease $title',
                icon: const Icon(Icons.remove),
                color: colors.textPrimary,
                disabledColor: colors.borderInteractive,
              ),
              SizedBox(
                width: 56,
                child: Text(
                  _display(value),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: type.bodyPrimary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
              IconButton(
                onPressed: canIncrease ? () => onChanged(higher) : null,
                tooltip: 'Increase $title',
                icon: const Icon(Icons.add),
                color: colors.textPrimary,
                disabledColor: colors.borderInteractive,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final subtitle = this.subtitle;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: Text(title, style: type.bodyPrimary),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: type.bodySecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minTileHeight: 56,
    );
  }
}

class _ChimeRow extends StatelessWidget {
  const _ChimeRow({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final current = AudioService.chimes[controller.settings.chimeId] ?? 'None';
    return ListTile(
      minTileHeight: 56,
      contentPadding: const EdgeInsets.only(left: 16, right: 12),
      title: Text('Completion Chime', style: type.bodyPrimary),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(current, style: type.bodySecondary),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: colors.textSecondary),
        ],
      ),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        builder: (_) => _ChimeSheet(controller: controller),
      ),
    );
  }
}

class _ChimeSheet extends StatelessWidget {
  const _ChimeSheet({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.screenPadding,
                0,
                AppTheme.screenPadding,
                8,
              ),
              child: Text('COMPLETION CHIME', style: type.headingSection),
            ),
            for (final MapEntry(key: id, value: name)
                in AudioService.chimes.entries)
              ListTile(
                minTileHeight: 56,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.screenPadding,
                ),
                selected: id == controller.settings.chimeId,
                title: Text(name, style: type.bodyPrimary),
                subtitle: id == AudioService.noneChimeId
                    ? null
                    : Text(
                        'Tap to select and preview',
                        style: type.bodySecondary,
                      ),
                trailing: id == controller.settings.chimeId
                    ? Icon(Icons.check, color: colors.textPrimary)
                    : null,
                onTap: () => controller.selectChime(id),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
