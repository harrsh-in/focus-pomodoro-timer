import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/clock_format.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../domain/cycle.dart';
import '../../domain/stats_models.dart';
import 'interval_row.dart';

// One cycle: totals when collapsed, one row per interval when expanded.
class CycleCard extends StatelessWidget {
  const CycleCard({super.key, required this.cycle, required this.onDelete});

  final Cycle cycle;
  final ValueChanged<HistoryEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    String format(int sec) => formatDuration(Duration(seconds: sec));
    String time(int epochMs) =>
        formatClock(context, DateTime.fromMillisecondsSinceEpoch(epochMs));
    final header =
        'Cycle · ${cycle.completedRounds.length} of ${cycle.totalRounds} rounds';
    final totals =
        '${time(cycle.startMs)}–${time(cycle.endMs)} · Breaks ${format(cycle.breakSec)}';

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Theme(
        // No divider lines above and below the open tile.
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          expansionAnimationStyle: const AnimationStyle(
            duration: AppMotion.slide,
            curve: AppMotion.curve,
          ),
          onExpansionChanged: (_) => haptic(),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: colors.textSecondary,
          collapsedIconColor: colors.textSecondary,
          tilePadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 4, 8),
          expandedAlignment: Alignment.centerLeft,
          title: Row(
            children: [
              Expanded(child: Text(header, style: type.bodyPrimary)),
              const SizedBox(width: 8),
              Text(
                '${format(cycle.focusSec)} focus',
                style: type.bodyPrimary.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          subtitle: Text(totals, style: type.bodySecondary),
          children: [
            for (final entry in cycle.intervals)
              IntervalRow(entry: entry, onDelete: () => onDelete(entry)),
          ],
        ),
      ),
    );
  }
}
