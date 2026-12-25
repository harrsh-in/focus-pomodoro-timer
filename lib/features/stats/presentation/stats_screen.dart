import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/segmented_bar.dart';
import '../data/stats_repository.dart';
import 'stats_controller.dart';
import 'widgets/history_day_section.dart';
import 'widgets/history_empty_state.dart';
import 'widgets/overview_tab.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({
    super.key,
    required this.controller,
    required this.dailyTarget,
    required this.onStartFocusing,
  });

  final StatsController controller;
  final Duration dailyTarget;

  // Empty-state action: switches to the Timer tab.
  final VoidCallback onStartFocusing;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

enum _StatsTab { overview, history }

class _StatsScreenState extends State<StatsScreen> {
  static const _tabItems = [
    SegmentedBarItem(value: _StatsTab.overview, label: 'Overview'),
    SegmentedBarItem(value: _StatsTab.history, label: 'History'),
  ];

  var _tab = _StatsTab.overview;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.summary;
        return ListView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          children: [
            Semantics(
              header: true,
              child: Text('Stats', style: type.headingScreen),
            ),
            const SizedBox(height: 16),
            SegmentedBar<_StatsTab>(
              items: _tabItems,
              selected: _tab,
              onSelected: (tab) => setState(() => _tab = tab),
            ),
            const SizedBox(height: 16),
            if (summary == null)
              const SizedBox.shrink()
            else if (_tab == _StatsTab.overview)
              OverviewTab(
                controller: controller,
                summary: summary,
                dailyTarget: widget.dailyTarget,
              )
            else if (controller.historyDays.isEmpty)
              HistoryEmptyState(onStartFocusing: widget.onStartFocusing)
            else ...[
              // One list item per day, so days off the screen are not built.
              for (final day in controller.historyDays)
                HistoryDaySection(controller: controller, day: day),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Showing the last ${StatsRepository.historyDays} days. Tap a day on the heatmap for older days.',
                  style: type.bodySecondary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
