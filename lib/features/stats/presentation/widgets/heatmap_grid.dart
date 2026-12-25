import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/heatmap.dart';
import '../../domain/stats_models.dart';
import 'heatmap_geometry.dart';
import 'heatmap_painter.dart';
import 'heatmap_weekday_labels.dart';

// The cells with their weekday names. A tap picks the nearest day.
class HeatmapGrid extends StatelessWidget {
  const HeatmapGrid({
    super.key,
    required this.range,
    required this.days,
    required this.today,
    required this.goal,
    required this.selected,
    required this.onSelect,
  });

  static const _labelWidth = 28.0;

  final HeatmapRange range;
  final Map<String, DayFocus> days;
  final DateTime today;
  final Duration goal;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final weeks = heatmapWeeks(today, range.weeks);
      final isYear = range == HeatmapRange.year;
      // 12 weeks fill the card; a year uses fixed small cells and scrolls.
      final cell = isYear
          ? 12.0
          : math.max(
              8.0,
              (constraints.maxWidth -
                      _labelWidth -
                      2 * HeatmapGeometry.pad -
                      HeatmapGeometry.gap * (weeks.length - 1)) /
                  weeks.length,
            );
      final geometry = HeatmapGeometry(weeks: weeks, today: today, cell: cell);
      final grid = SizedBox(
        width: geometry.width,
        height: geometry.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (details) {
            haptic();
            onSelect(geometry.snap(details.localPosition));
          },
          child: CustomPaint(
            painter: HeatmapPainter(
              geometry: geometry,
              days: days,
              goalSec: goal.inSeconds,
              selected: selected,
              isYear: isYear,
              colors: AppColors.of(context),
              // Painted text takes no font from the page on its own.
              labelStyle: DefaultTextStyle.of(context).style
                  .merge(AppTypography.of(context).captionMono),
            ),
          ),
        ),
      );
      return Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Focus heatmap, ${isYear ? 'last year' : 'last 12 weeks'}',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeatmapWeekdayLabels(geometry: geometry, width: _labelWidth),
            Expanded(
              child: isYear
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      // Opens at the right end, which is today.
                      reverse: true,
                      child: grid,
                    )
                  : grid,
            ),
          ],
        ),
      );
    },
  );
}
