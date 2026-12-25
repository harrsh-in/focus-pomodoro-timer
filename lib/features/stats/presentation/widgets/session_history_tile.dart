import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/clock_format.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/stats_models.dart';
import 'entry_row.dart';

class SessionHistoryTile extends StatelessWidget {
  const SessionHistoryTile({
    super.key,
    required this.entry,
    required this.onDelete,
  });

  final HistoryEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final end = DateTime.fromMillisecondsSinceEpoch(entry.completedAtMs);
    return EntryRow(
      tagColorHex: entry.tagColorHex,
      title: entry.tagName ?? 'No tag',
      times:
          '${formatClock(context, entry.start)} – ${formatClock(context, end)}',
      trailing: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(
          formatDuration(Duration(seconds: entry.durationSec)),
          style: AppTypography.of(context).bodyPrimary
              .copyWith(fontFeatures: AppTypography.tabularFigures),
        ),
      ),
      onDelete: onDelete,
    );
  }
}
