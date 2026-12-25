import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../stats_controller.dart';

// "Today 1h 15m of 1h 40m", with words as well as numbers when met.
class GoalCaption extends StatelessWidget {
  const GoalCaption({super.key, required this.stats, required this.goal});

  final StatsController stats;
  final Duration goal;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return ListenableBuilder(
      listenable: stats,
      builder: (context, _) {
        final summary = stats.summary;
        if (summary == null) return const SizedBox(height: 16);
        final done = Duration(seconds: summary.todayFocusSec);
        final met = done >= goal;
        return Semantics(
          label:
              'Today: ${spokenDuration(done)} of ${spokenDuration(goal)}${met ? ', goal met' : ''}',
          excludeSemantics: true,
          child: Text(
            'Today ${formatDuration(done)} of ${formatDuration(goal)}${met ? ' · Goal met' : ''}',
            style: type.captionMono,
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
}
