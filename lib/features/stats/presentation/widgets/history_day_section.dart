import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/history_grouping.dart';
import '../stats_controller.dart';
import 'confirm_delete_session.dart';
import 'cycle_card.dart';

// One day of History: its heading and the cycles that began on it.
class HistoryDaySection extends StatelessWidget {
  const HistoryDaySection({
    super.key,
    required this.controller,
    required this.day,
  });

  final StatsController controller;
  final HistoryDay day;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(
          header: true,
          child: Text(
            formatDayHeader(day.day, controller.loadedAt),
            style: AppTypography.of(context).bodySecondary,
          ),
        ),
      ),
      for (final cycle in day.cycles)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CycleCard(
            cycle: cycle,
            onDelete: (entry) =>
                confirmDeleteSession(context, controller, entry),
          ),
        ),
    ],
  );
}
