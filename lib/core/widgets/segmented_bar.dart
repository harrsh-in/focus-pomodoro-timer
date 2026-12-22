import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

class SegmentedBarItem<T> {
  const SegmentedBarItem({
    required this.value,
    required this.label,
    this.icon,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// Spoken label when it differs from [label], such as "Dark theme".
  final String? semanticLabel;
}

/// Equal-width segments with one shared indicator that slides to the
/// selected one. Material's SegmentedButton is not used: its selected fill
/// brings in an accent colour.
class SegmentedBar<T> extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<SegmentedBarItem<T>> items;
  final T selected;

  /// Null disables the bar, for example while the timer runs.
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    const radius = BorderRadius.all(Radius.circular(AppTheme.cardRadius));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    const curve = Curves.easeOutCubic;
    final count = items.length;
    final index = items.indexWhere((i) => i.value == selected);
    return Container(
      height: AppTheme.minTouchTarget,
      decoration: BoxDecoration(color: colors.bgSurface, borderRadius: radius),
      child: Stack(
        children: [
          // One shared indicator slides between segments instead of each
          // segment toggling its own background.
          AnimatedAlign(
            alignment: Alignment(-1 + 2 * index / (count - 1), 0),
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
              for (final item in items)
                Expanded(child: _segment(context, item, duration, curve)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    SegmentedBarItem<T> item,
    Duration duration,
    Curve curve,
  ) {
    final colors = AppColors.of(context);
    final isSelected = item.value == selected;
    final onSelected = this.onSelected;
    // Unselected labels dim when the bar is disabled, so it looks inactive.
    final color = isSelected
        ? colors.textPrimary
        : onSelected == null
        ? colors.borderInteractive
        : colors.textSecondary;
    final icon = item.icon;
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: onSelected != null,
      label: item.semanticLabel ?? item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelected == null ? null : () => onSelected(item.value),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // Scales the content down instead of truncating it at large font
            // sizes; the segments share a narrow row.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: color),
                      const SizedBox(width: 6),
                    ],
                    AnimatedDefaultTextStyle(
                      duration: duration,
                      curve: curve,
                      style: AppTypography.of(context).labelPill
                          .copyWith(color: color),
                      child: Text(item.label, maxLines: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
