import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import 'heat_fill.dart';

// One sample cell of the legend, drawn like the cells of the grid.
class HeatmapSwatch extends StatelessWidget {
  const HeatmapSwatch({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: 12,
      height: 12,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: heatFill(colors, level),
        borderRadius: BorderRadius.circular(3),
        border: switch (heatOutline(colors, level)) {
          final outline? => Border.all(color: outline),
          null => null,
        },
      ),
      child: level == 3
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.bgSurface,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 3),
            )
          : null,
    );
  }
}
