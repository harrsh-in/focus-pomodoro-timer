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
    const radius = BorderRadius.all(Radius.circular(AppTheme.cardRadius));
    return Container(
      height: AppTheme.minTouchTarget,
      decoration: const BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: radius,
      ),
      child: Row(
        children: [
          for (final type in SessionType.values)
            Expanded(child: _segment(type, radius)),
        ],
      ),
    );
  }

  Widget _segment(SessionType type, BorderRadius radius) {
    final isSelected = type == selected;
    final onSelected = this.onSelected;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: onSelected != null,
      child: Material(
        color: isSelected ? AppColors.bgSurfaceElevated : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: isSelected
              ? const BorderSide(color: AppColors.borderInteractive)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelected == null ? null : () => onSelected(type),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // Scales the label down instead of truncating it at large font
            // sizes; three segments share a narrow row.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _labels[type]!,
                  maxLines: 1,
                  style: AppTypography.labelPill.copyWith(
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
