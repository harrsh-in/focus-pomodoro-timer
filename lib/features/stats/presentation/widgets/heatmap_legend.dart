import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import 'heatmap_swatch.dart';

// Swatches with the real thresholds, so colour is never the only key.
class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({super.key, required this.goal});

  final Duration goal;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    // Whole minutes: sessions are whole minutes, so the labels match heatLevel exactly.
    final half = formatDuration(
      Duration(minutes: (goal.inSeconds / 120).ceil()),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final (level, text) in [
          (0, '0'),
          (1, '<$half'),
          (2, '$half+'),
          (3, '${formatDuration(goal)} goal'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HeatmapSwatch(level: level),
              const SizedBox(width: 4),
              Text(text, style: type.captionMono),
            ],
          ),
      ],
    );
  }
}
