import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/fade_on_change.dart';
import '../../../../core/widgets/swipe_steps.dart';
import '../../domain/stats_models.dart';
import '../stats_controller.dart';
import 'confirm_delete_session.dart';
import 'session_history_tile.dart';

// The day picked in the heatmap, with its sessions. Previous and next buttons, or a swipe, step one day, so the small heatmap cells never need a precise tap.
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
    final day = controller.selectedDay;
    final total = dayTotals[FocusSessionRecord.formatDayKey(day)];
    // Day keys sort by date. Nothing exists before the first one.
    final firstKey = (dayTotals.keys.toList()..sort()).firstOrNull;
    final canGoBack = firstKey != null && day.isAfter(DateTime.parse(firstKey));
    final canGoForward = day.isBefore(controller.today);
    void step(int days) =>
        controller.selectDay(DateTime(day.year, day.month, day.day + days));
    final onPrevious = canGoBack ? () => step(-1) : null;
    final onNext = canGoForward ? () => step(1) : null;
    final title = formatDayHeader(day, controller.loadedAt);
    return SwipeSteps(
      onPrevious: onPrevious,
      onNext: onNext,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: withHaptic(onPrevious),
                tooltip: 'Previous day',
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: FadeOnChange(
                  value: day,
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      total == null
                          ? '$title · No focus'
                          : '$title · ${formatDuration(Duration(seconds: total.sec))} · ${countOf(total.sessions, 'session')}',
                      textAlign: TextAlign.center,
                      style: AppTypography.of(context).bodyPrimary,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: withHaptic(onNext),
                tooltip: 'Next day',
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          // Days differ in their number of sessions: the panels below slide, not jump.
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.slide),
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: FadeOnChange(
              value: day,
              child: Column(
                children: [
                  for (final entry in controller.dayEntries)
                    SessionHistoryTile(
                      entry: entry,
                      onDelete: () =>
                          confirmDeleteSession(context, controller, entry),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
