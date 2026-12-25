import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/clock_format.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/stats_models.dart';
import 'entry_row.dart';

// One interval of an open cycle card.
class IntervalRow extends StatelessWidget {
  const IntervalRow({super.key, required this.entry, required this.onDelete});

  final HistoryEntry entry;
  final VoidCallback onDelete;

  // Whole text, so the outcome is never colour or position alone.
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
    final tagColorHex = entry.sessionType == SessionType.focus
        ? entry.tagColorHex
        : null;
    final end = formatClock(
      context,
      DateTime.fromMillisecondsSinceEpoch(entry.completedAtMs),
    );
    return EntryRow(
      tagColorHex: tagColorHex,
      title:
          'Round ${entry.roundNumber} · ${entry.sessionType.label}${entry.tagName == null || tagColorHex == null ? '' : ' · ${entry.tagName}'}',
      // A skipped interval that never started has no start to show.
      times: entry.startedAtMs == null
          ? end
          : '${formatClock(context, entry.start)} – $end',
      trailing: Text(
        _outcome(),
        style: AppTypography.of(context).bodySecondary
            .copyWith(fontFeatures: AppTypography.tabularFigures),
      ),
      onDelete: onDelete,
    );
  }
}
