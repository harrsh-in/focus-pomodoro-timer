import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/clock_format.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../../../core/widgets/tag_dot.dart';
import '../../../timer/domain/timer_models.dart';
import '../../domain/cycle.dart';
import '../../domain/stats_models.dart';

/// One cycle: totals when collapsed, one row per interval when expanded.
class CycleCard extends StatelessWidget {
  const CycleCard({super.key, required this.cycle, required this.onDelete});

  final Cycle cycle;
  final ValueChanged<HistoryEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    String dur(int sec) => formatDuration(Duration(seconds: sec));
    String time(int ms) =>
        formatClock(context, DateTime.fromMillisecondsSinceEpoch(ms));
    final c = cycle;
    final wall = dur(c.wallSec);
    final header =
        'Cycle · ${c.completedRounds.length} of ${c.totalRounds} rounds';
    // Short stretches add noise, so Paused and Waiting appear from a minute.
    final totals = [
      '${time(c.startMs)}–${time(c.endMs)}',
      'Focus ${dur(c.focusSec)}',
      'Breaks ${dur(c.breakSec)}',
      if (c.pausedSec >= 60) 'Paused ${dur(c.pausedSec)}',
      if (c.waitingSec >= 60) 'Waiting ${dur(c.waitingSec)}',
    ].join(' · ');
    final extra = c.wallSec - c.plannedSec;
    final planned =
        'Planned ${dur(c.plannedSec)}'
        '${extra.abs() >= 60 ? ' (${extra > 0 ? '+' : '-'}${dur(extra.abs())})' : ''}';

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Theme(
        // No divider lines above and below the open tile; the card has its
        // own border.
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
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
                wall,
                style: type.bodyPrimary.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(totals, style: type.bodySecondary),
              Text(planned, style: type.bodySecondary),
              if (c.settingsChanged)
                Text(
                  'Settings changed during this cycle',
                  style: type.bodySecondary,
                ),
            ],
          ),
          children: [
            for (final e in c.intervals)
              _IntervalRow(entry: e, onDelete: () => onDelete(e)),
          ],
        ),
      ),
    );
  }
}

class _IntervalRow extends StatelessWidget {
  const _IntervalRow({required this.entry, required this.onDelete});

  final HistoryEntry entry;
  final VoidCallback onDelete;

  /// Whole text, so the outcome is never colour or position alone.
  String _outcome() {
    final run = formatDuration(Duration(seconds: entry.durationSec));
    return switch (entry.outcome) {
      SessionOutcome.completed => run,
      SessionOutcome.skipped =>
        entry.durationSec == 0 ? 'Skipped' : 'Skipped at $run',
      SessionOutcome.stopped => 'Stopped at $run',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final tagColor = entry.sessionType == SessionType.focus
        ? entry.tagColorHex
        : null;
    final end = formatClock(
      context,
      DateTime.fromMillisecondsSinceEpoch(entry.completedAtMs),
    );
    // A skipped interval that never started has no start to show.
    final times = entry.startedAtMs == null
        ? end
        : '${formatClock(context, entry.start)} – $end';

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: tagColor == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: TagDot(color: colors.tag(tagColor)),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Round ${entry.roundNumber} · ${entry.sessionType.label}'
                  '${entry.tagName == null || tagColor == null ? '' : ' · ${entry.tagName}'}',
                  style: type.bodyPrimary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  times,
                  style: type.bodySecondary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _outcome(),
            style: type.bodySecondary.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          SizedBox.square(
            dimension: AppTheme.minTouchTarget,
            child: IconButton(
              onPressed: onDelete,
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, size: 20),
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
