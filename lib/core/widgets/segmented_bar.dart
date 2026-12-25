import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import 'segmented_bar_item.dart';
import 'segmented_bar_segment.dart';

export 'segmented_bar_item.dart';

// Equal-width segments with one shared indicator that slides to the selected one. Material's SegmentedButton is not used: its selected fill does not slide.
class SegmentedBar<T> extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<SegmentedBarItem<T>> items;
  final T selected;

  // Null disables the bar, for example while the timer runs: the track fades away and only the selected segment stays filled.
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration = AppMotion.of(context, AppMotion.slide);
    final count = items.length;
    final index = items.indexWhere((item) => item.value == selected);
    return AnimatedContainer(
      duration: duration,
      curve: AppMotion.curve,
      height: AppTheme.minTouchTarget,
      decoration: BoxDecoration(
        color: colors.accentSoft.withValues(alpha: onSelected == null ? 0 : 1),
        borderRadius: AppTheme.corners,
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(-1 + 2 * index / (count - 1), 0),
            duration: duration,
            curve: AppMotion.curve,
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: AppTheme.corners,
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final item in items)
                Expanded(
                  child: SegmentedBarSegment(
                    item: item,
                    selected: item.value == selected,
                    onTap: switch (onSelected) {
                      final onSelected? => () => onSelected(item.value),
                      null => null,
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
