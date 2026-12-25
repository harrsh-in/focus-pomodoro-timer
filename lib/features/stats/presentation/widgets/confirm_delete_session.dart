import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/utils/clock_format.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../domain/stats_models.dart';
import '../stats_controller.dart';

// Asks before the interval is deleted for good.
Future<void> confirmDeleteSession(
  BuildContext context,
  StatsController controller,
  HistoryEntry entry,
) async {
  final confirmed = await confirmDialog(
    context,
    title: 'Delete ${_describe(entry)} (${formatClock(context, entry.start)})?',
    message:
        'This removes it from your ${entry.countsInStats ? 'stats' : 'history'}. It cannot be undone.',
    cancelLabel: 'Keep',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (confirmed) await controller.deleteSession(entry.id);
}

// Names the interval: "25m Coding session", "skipped short break", ...
String _describe(HistoryEntry entry) {
  final run = formatDuration(Duration(seconds: entry.durationSec));
  final tag = entry.tagName == null ? '' : '${entry.tagName} ';
  final type = entry.sessionType.label.toLowerCase();
  return switch ((entry.sessionType, entry.outcome)) {
    (SessionType.focus, SessionOutcome.completed) => '$run ${tag}session',
    (_, SessionOutcome.completed) => '$run $type',
    _ => '${entry.outcome.name} $type',
  };
}
