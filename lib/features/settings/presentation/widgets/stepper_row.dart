import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../settings_controller.dart';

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

  String _display(int amount) => switch (unit) {
    SettingUnit.minutes => formatDuration(Duration(minutes: amount)),
    SettingUnit.rounds => '$amount',
    SettingUnit.percent => '$amount%',
  };

  String _spoken(int amount) => switch (unit) {
    SettingUnit.minutes => spokenDuration(Duration(minutes: amount)),
    SettingUnit.rounds => '$amount rounds',
    SettingUnit.percent => '$amount percent',
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final lower = value - range.step;
    final higher = value + range.step;
    final canDecrease = lower >= range.min;
    final canIncrease = higher <= range.max;

    // Exposed to TalkBack as one adjustable control (swipe up/down); the visible buttons stay for touch.
    return Semantics(
      label: title,
      value: _spoken(value),
      increasedValue: canIncrease ? _spoken(higher) : null,
      decreasedValue: canDecrease ? _spoken(lower) : null,
      onIncrease: canIncrease ? () => onChanged(higher) : null,
      onDecrease: canDecrease ? () => onChanged(lower) : null,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTheme.minRowHeight),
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
