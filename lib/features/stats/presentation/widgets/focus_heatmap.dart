import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/fade_on_change.dart';
import '../../../../core/widgets/segmented_bar.dart';
import '../../domain/heatmap.dart';
import '../../domain/stats_models.dart';
import 'heatmap_grid.dart';
import 'heatmap_legend.dart';

// Focus per day as a grid of week columns (Monday first) with the day's level against the daily goal, a legend and a summary line.
class FocusHeatmap extends StatefulWidget {
  const FocusHeatmap({
    super.key,
    required this.days,
    required this.today,
    required this.goal,
    required this.selected,
    required this.onSelect,
  });

  final Map<String, DayFocus> days;

  // Local midnight of today.
  final DateTime today;
  final Duration goal;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  State<FocusHeatmap> createState() => _FocusHeatmapState();
}

class _FocusHeatmapState extends State<FocusHeatmap> {
  static const _rangeItems = [
    SegmentedBarItem(value: HeatmapRange.weeks12, label: '12 weeks'),
    SegmentedBarItem(value: HeatmapRange.year, label: 'Year'),
  ];

  var _range = HeatmapRange.weeks12;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedBar<HeatmapRange>(
          items: _rangeItems,
          selected: _range,
          onSelected: (range) => setState(() => _range = range),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.slide),
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          child: FadeOnChange(
            value: _range,
            child: HeatmapGrid(
              range: _range,
              days: widget.days,
              today: widget.today,
              goal: widget.goal,
              selected: widget.selected,
              onSelect: widget.onSelect,
            ),
          ),
        ),
        const SizedBox(height: 8),
        HeatmapLegend(goal: widget.goal),
        const SizedBox(height: 8),
        Text(_summary(), style: type.bodySecondary),
      ],
    );
  }

  String _summary() {
    if (widget.days.isEmpty) return 'Your focus days will fill in here.';
    var bestKey = '';
    var bestSec = 0;
    for (final MapEntry(:key, :value) in widget.days.entries) {
      // Ties go to the later day.
      if (value.sec > bestSec ||
          (value.sec == bestSec && key.compareTo(bestKey) > 0)) {
        bestKey = key;
        bestSec = value.sec;
      }
    }
    final best = formatDayShort(DateTime.parse(bestKey));
    return '${widget.days.length} active days · Best: $best (${formatDuration(Duration(seconds: bestSec))}) · Longest streak ${longestStreak(widget.days.keys)}d';
  }
}
