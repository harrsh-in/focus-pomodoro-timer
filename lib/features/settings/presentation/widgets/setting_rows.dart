import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/surface_card.dart';
import '../settings_controller.dart';

/// Card with hairline dividers between rows.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    padding: EdgeInsets.zero,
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

enum SettingUnit { minutes, rounds, percent }

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.title,
    required this.value,
    required this.range,
    required this.unit,
    required this.onChanged,
  });

  final String title;
  final int value;
  final SettingRange range;
  final SettingUnit unit;
  final ValueChanged<int> onChanged;

  String _display(int v) => switch (unit) {
    SettingUnit.minutes => formatDuration(Duration(minutes: v)),
    SettingUnit.rounds => '$v',
    SettingUnit.percent => '$v%',
  };

  String _spoken(int v) => switch (unit) {
    SettingUnit.minutes => spokenDuration(Duration(minutes: v)),
    SettingUnit.rounds => '$v rounds',
    SettingUnit.percent => '$v percent',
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

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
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

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.current,
    required this.onTap,
  });

  final String title;
  final String current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return ListTile(
      minTileHeight: 56,
      contentPadding: const EdgeInsets.only(left: 16, right: 12),
      title: Text(title, style: type.bodyPrimary),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(current, style: type.bodySecondary),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: colors.textSecondary),
        ],
      ),
      onTap: onTap,
    );
  }
}
