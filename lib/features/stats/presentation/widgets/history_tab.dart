import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../data/stats_repository.dart';
import '../stats_controller.dart';
import 'history_day_section.dart';
import 'history_empty_state.dart';

// The cycles of the last days, newest day first.
class HistoryTab extends StatelessWidget {
  const HistoryTab({
    super.key,
    required this.controller,
    required this.onStartFocusing,
  });

  final StatsController controller;
  final VoidCallback onStartFocusing;

  @override
  Widget build(BuildContext context) => ListView(
    // Cards start closer to the edge than text.
    padding: const EdgeInsets.all(8),
    children: controller.historyDays.isEmpty
        ? [HistoryEmptyState(onStartFocusing: onStartFocusing)]
        : [
            // One list item per day, so days off the screen are not built.
            for (final day in controller.historyDays)
              HistoryDaySection(controller: controller, day: day),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: Text(
                'Showing the last ${StatsRepository.historyDays} days. Tap a day on the heatmap for older days.',
                style: AppTypography.of(context).bodySecondary,
              ),
            ),
          ],
  );
}
