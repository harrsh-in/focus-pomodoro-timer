import 'package:material_ui/material_ui.dart';

import '../platform/haptics.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import 'segmented_bar_item.dart';

// One tappable label of a SegmentedBar. A null [onTap] shows it disabled.
class SegmentedBarSegment extends StatelessWidget {
  const SegmentedBarSegment({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SegmentedBarItem<Object?> item;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // Unselected labels dim when the bar is disabled, so it looks inactive.
    final color = selected
        ? colors.onAccent
        : onTap == null
        ? colors.textMuted
        : colors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: item.semanticLabel ?? item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // Scales the content down instead of truncating it at large font sizes; the segments share a narrow row.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: TweenAnimationBuilder(
                  tween: ColorTween(end: color),
                  duration: AppMotion.of(context, AppMotion.slide),
                  curve: AppMotion.curve,
                  builder: (context, tint, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (item.icon case final icon?)
                        Icon(icon, size: 18, color: tint),
                      Text(
                        item.label,
                        maxLines: 1,
                        style: AppTypography.of(context).labelPill
                            .copyWith(color: tint),
                      ),
                    ],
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
