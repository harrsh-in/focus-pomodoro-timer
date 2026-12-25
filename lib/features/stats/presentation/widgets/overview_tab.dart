import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../domain/stats_models.dart';
import '../stats_controller.dart';
import 'day_panel.dart';
import 'focus_heatmap.dart';
import 'kpi_card.dart';
import 'tag_breakdown.dart';
import 'weekly_focus_chart.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({
    super.key,
    required this.controller,
    required this.summary,
    required this.dailyTarget,
  });

  final StatsController controller;
  final StatsSummary summary;
  final Duration dailyTarget;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final focusToday = Duration(seconds: summary.todayFocusSec);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: KpiCard(
                  label: 'Focus today',
                  value: formatDuration(focusToday),
                  spokenValue: spokenDuration(focusToday),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KpiCard(
                  label: 'Sessions today',
                  value: '${summary.todaySessions}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KpiCard(
                  label: 'Streak',
                  value: '${summary.streakDays}d',
                  spokenValue: countOf(summary.streakDays, 'day'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Column(
            children: [
              FocusHeatmap(
                days: summary.dayTotals,
                today: controller.today,
                goal: dailyTarget,
                selected: controller.selectedDay,
                onSelect: controller.selectDay,
              ),
              const Divider(height: 24),
              DayPanel(controller: controller, dayTotals: summary.dayTotals),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: SectionHeader('LAST 7 DAYS', bottomPadding: 0),
                  ),
                  Text(
                    'Target ${formatDuration(dailyTarget)}',
                    style: type.captionMono,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 180,
                child: WeeklyFocusChart(
                  days: summary.lastSevenDays,
                  targetSec: dailyTarget.inSeconds,
                ),
              ),
            ],
          ),
        ),
        if (summary.tagBreakdown.isNotEmpty) ...[
          const SizedBox(height: 16),
          SurfaceCard(child: TagBreakdown(totals: summary.tagBreakdown)),
        ],
        if (controller.insights.isNotEmpty) ...[
          const SizedBox(height: 16),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader('INSIGHTS', bottomPadding: 12),
                for (final line in controller.insights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(line, style: type.bodyPrimary),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
