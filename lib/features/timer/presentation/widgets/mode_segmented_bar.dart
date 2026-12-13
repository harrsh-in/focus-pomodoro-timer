import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/timer_models.dart';

class ModeSegmentedBar extends StatelessWidget {
  const ModeSegmentedBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final SessionType selected;

  /// Null disables the bar (while the timer runs).
  final ValueChanged<SessionType>? onSelected;

  static const _labels = {
    SessionType.focus: 'Focus',
    SessionType.shortBreak: 'Short Break',
    SessionType.longBreak: 'Long Break',
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    const radius = BorderRadius.all(Radius.circular(AppTheme.cardRadius));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    const curve = Curves.easeOutCubic;
    final count = SessionType.values.length;
    return Container(
      height: AppTheme.minTouchTarget,
      decoration: BoxDecoration(color: colors.bgSurface, borderRadius: radius),
      child: Stack(
        children: [
          // One shared indicator slides between segments instead of each
          // segment toggling its own background.
          AnimatedAlign(
            alignment: Alignment(-1 + 2 * selected.index / (count - 1), 0),
            duration: duration,
            curve: curve,
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.bgSurfaceElevated,
                  borderRadius: radius,
                  border: Border.all(color: colors.borderInteractive),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final type in SessionType.values)
                Expanded(child: _segment(context, type, duration, curve)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    SessionType type,
    Duration duration,
    Curve curve,
  ) {
    final colors = AppColors.of(context);
    final isSelected = type == selected;
    final onSelected = this.onSelected;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: onSelected != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelected == null ? null : () => onSelected(type),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          // Scales the label down instead of truncating it at large font
          // sizes; three segments share a narrow row.
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedDefaultTextStyle(
                duration: duration,
                curve: curve,
                style: AppTypography.of(context).labelPill.copyWith(
                  color: isSelected ? colors.textPrimary : colors.textSecondary,
                ),
                child: Text(_labels[type]!, maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
