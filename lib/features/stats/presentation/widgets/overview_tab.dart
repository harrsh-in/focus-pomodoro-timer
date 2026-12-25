import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/stats_models.dart';
import '../stats_controller.dart';
import 'day_panel.dart';
import 'focus_heatmap.dart';
import 'kpi_figure.dart';
import 'stats_panel.dart';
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
    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        StatsPanel(
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: KpiFigure(
                  label: 'Focus today',
                  value: formatDuration(focusToday),
                  spokenValue: spokenDuration(focusToday),
                ),
              ),
              Expanded(
                child: KpiFigure(
                  label: 'Sessions today',
                  value: '${summary.todaySessions}',
                ),
              ),
              Expanded(
                child: KpiFigure(
                  label: 'Streak',
                  value: '${summary.streakDays}d',
                  spokenValue: countOf(summary.streakDays, 'day'),
                ),
              ),
            ],
          ),
        ),
        StatsPanel(
          icon: Icons.date_range_outlined,
          title: 'Focus days',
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
        StatsPanel(
          icon: Icons.bar_chart,
          title: 'Last 7 days',
          child: Column(
            spacing: 12,
            children: [
              SizedBox(
                height: 180,
                child: WeeklyFocusChart(
                  days: summary.lastSevenDays,
                  targetSec: dailyTarget.inSeconds,
                ),
              ),
              Text(
                'Target ${formatDuration(dailyTarget)}',
                style: type.captionMono,
              ),
            ],
          ),
        ),
        if (summary.tagBreakdown.isNotEmpty)
          StatsPanel(
            icon: Icons.label_outline,
            title: 'By tag',
            child: TagBreakdown(totals: summary.tagBreakdown),
          ),
        if (controller.insights.isNotEmpty)
          StatsPanel(
            icon: Icons.lightbulb_outline,
            title: 'Insights',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                for (final line in controller.insights)
                  Text(line, style: type.bodyPrimary),
              ],
            ),
          ),
      ],
    );
  }
}
