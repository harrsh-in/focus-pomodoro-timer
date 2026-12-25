import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/fade_on_change.dart';
import '../timer_controller.dart';
import 'circular_timer_ring.dart';

// The countdown in its ring, with the round below it.
class TimerRing extends StatelessWidget {
  const TimerRing({super.key, required this.controller, required this.size});

  final TimerController controller;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final state = controller.state;
    final isFocus = state.sessionType == SessionType.focus;
    final remainingMs = controller.displayRemainingMs;
    final scale = size / CircularTimerRing.specSize;
    // A break shows the round that follows it; after the long break, a new cycle.
    final (roundLabel, spokenRound) = switch (state.sessionType) {
      SessionType.focus => (
        'ROUND ${state.currentRound} OF ${state.totalRounds}',
        'round ${state.currentRound} of ${state.totalRounds}',
      ),
      SessionType.shortBreak => (
        'NEXT: ROUND ${state.currentRound + 1} OF ${state.totalRounds}',
        'next round ${state.currentRound + 1} of ${state.totalRounds}',
      ),
      SessionType.longBreak => (
        'CYCLE DONE · NEXT: ROUND 1',
        'cycle done, next round 1',
      ),
    };
    // Whole minutes only, so screen readers never track per-second changes.
    final spokenRemaining = spokenDuration(
      Duration(minutes: (remainingMs / Duration.millisecondsPerMinute).ceil()),
    );

    return Semantics(
      label:
          '${state.sessionType.label}, about $spokenRemaining remaining, $spokenRound',
      excludeSemantics: true,
      child: CircularTimerRing(
        size: size,
        progress: controller.displayProgress,
        color: isFocus ? colors.accent : colors.accentBreak,
        trackColor: isFocus ? colors.accentSoft : colors.accentBreakSoft,
        // The round or mode changed: the new countdown fades in.
        child: FadeOnChange(
          value: (state.sessionType, state.currentRound),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatCountdown(remainingMs),
                  // display.timer is specified for the 260dp ring; digits scale with the ring so the proportions stay the same.
                  style: type.displayTimer.apply(
                    fontSizeFactor: scale,
                    letterSpacingFactor: scale,
                  ),
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(roundLabel, style: type.captionMono, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
