import 'package:material_ui/material_ui.dart';

import '../../../core/platform/haptics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/fade_on_change.dart';
import '../../../core/widgets/tab_pages.dart';
import 'stats_controller.dart';
import 'widgets/history_tab.dart';
import 'widgets/overview_tab.dart';

// The recorded sessions in two tabs: Overview and History.
class StatsScreen extends StatelessWidget {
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
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.screenPadding,
            20,
            AppTheme.screenPadding,
            8,
          ),
          child: Semantics(
            header: true,
            child: Text(
              'Stats',
              style: AppTypography.of(context).headingScreen,
            ),
          ),
        ),
        TabBar(
          onTap: (_) => haptic(),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'History'),
          ],
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final summary = controller.summary;
              return FadeOnChange(
                value: summary == null,
                child: summary == null
                    ? const SizedBox.expand()
                    : TabPages([
                        OverviewTab(
                          controller: controller,
                          summary: summary,
                          dailyTarget: dailyTarget,
                        ),
                        HistoryTab(
                          controller: controller,
                          onStartFocusing: onStartFocusing,
                        ),
                      ]),
              );
            },
          ),
        ),
      ],
    ),
  );
}
