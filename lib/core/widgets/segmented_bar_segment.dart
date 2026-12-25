import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'segmented_bar_item.dart';

// One tappable label of a SegmentedBar. A null [onTap] shows it disabled.
class SegmentedBarSegment extends StatelessWidget {
  const SegmentedBarSegment({
    super.key,
    required this.item,
    required this.selected,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final SegmentedBarItem<Object?> item;
  final bool selected;
  final Duration duration;
  final Curve curve;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // Unselected labels dim when the bar is disabled, so it looks inactive.
    final color = selected
        ? colors.textPrimary
        : onTap == null
        ? colors.borderInteractive
        : colors.textSecondary;
    final icon = item.icon;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: item.semanticLabel ?? item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // Scales the content down instead of truncating it at large font sizes; the segments share a narrow row.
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
