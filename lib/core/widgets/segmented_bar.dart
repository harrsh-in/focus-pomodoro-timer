import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'segmented_bar_item.dart';
import 'segmented_bar_segment.dart';

export 'segmented_bar_item.dart';

// Equal-width segments with one shared indicator that slides to the selected one. Material's SegmentedButton is not used: its selected fill brings in an accent colour.
class SegmentedBar<T> extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<SegmentedBarItem<T>> items;
  final T selected;

  // Null disables the bar, for example while the timer runs.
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
    final index = items.indexWhere((item) => item.value == selected);
    return Container(
      height: AppTheme.minTouchTarget,
      decoration: BoxDecoration(color: colors.bgSurface, borderRadius: radius),
      child: Stack(
        children: [
          // One shared indicator slides between segments instead of each segment toggling its own background.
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
                Expanded(
                  child: SegmentedBarSegment(
                    item: item,
                    selected: item.value == selected,
                    duration: duration,
                    curve: curve,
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
