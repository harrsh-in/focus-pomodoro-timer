import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/stats_models.dart';
import '../stats_controller.dart';
import 'confirm_delete_session.dart';
import 'session_history_tile.dart';

// The day picked in the heatmap, with its sessions. Previous and next buttons step one day, so the small heatmap cells never need a precise tap.
class DayPanel extends StatelessWidget {
  const DayPanel({
    super.key,
    required this.controller,
    required this.dayTotals,
  });

  final StatsController controller;
  final Map<String, DayFocus> dayTotals;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final colors = AppColors.of(context);
    final day = controller.selectedDay;
    final total = dayTotals[FocusSessionRecord.formatDayKey(day)];
    // Day keys sort by date. Nothing exists before the first one.
    final firstKey = (dayTotals.keys.toList()..sort()).firstOrNull;
    final canGoBack = firstKey != null && day.isAfter(DateTime.parse(firstKey));
    void step(int days) =>
        controller.selectDay(DateTime(day.year, day.month, day.day + days));
    final title = formatDayHeader(day, controller.loadedAt);
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: canGoBack ? () => step(-1) : null,
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              color: colors.textPrimary,
              disabledColor: colors.borderInteractive,
            ),
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  total == null
                      ? '$title · No focus'
                      : '$title · ${formatDuration(Duration(seconds: total.sec))} · ${countOf(total.sessions, 'session')}',
                  textAlign: TextAlign.center,
                  style: type.bodyPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: day.isBefore(controller.today) ? () => step(1) : null,
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              color: colors.textPrimary,
              disabledColor: colors.borderInteractive,
            ),
          ],
        ),
        for (final entry in controller.dayEntries)
          SessionHistoryTile(
            entry: entry,
            onDelete: () => confirmDeleteSession(context, controller, entry),
          ),
      ],
    );
  }
}
