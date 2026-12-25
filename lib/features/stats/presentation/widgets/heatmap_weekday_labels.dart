import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import 'heatmap_geometry.dart';

class HeatmapWeekdayLabels extends StatelessWidget {
  const HeatmapWeekdayLabels({
    super.key,
    required this.geometry,
    required this.width,
  });

  final HeatmapGeometry geometry;
  final double width;

  static const _names = {0: 'Mon', 2: 'Wed', 4: 'Fri'};

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.of(context).captionMono;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            SizedBox(height: geometry.top),
            for (var row = 0; row < 7; row++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: row < 6 ? HeatmapGeometry.gap : 0,
                ),
                child: SizedBox(
                  height: geometry.cell,
                  child: switch (_names[row]) {
                    final name? => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(name, style: style),
                    ),
                    null => null,
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
