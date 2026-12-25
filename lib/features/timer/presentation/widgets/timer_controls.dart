import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../timer_controller.dart';
import 'circle_button.dart';
import 'primary_button.dart';

// Reset, Start or Pause, and Skip.
class TimerControls extends StatelessWidget {
  const TimerControls({super.key, required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.state.status;
    final isRunning = status == TimerStatus.running;
    final primaryLabel = switch (status) {
      TimerStatus.running => 'Pause',
      TimerStatus.paused => 'Resume',
      TimerStatus.idle || TimerStatus.completed => 'Start',
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleButton(
          icon: Icons.replay,
          label: controller.isAtIntervalStart ? 'Start over' : 'Reset interval',
          onPressed: !controller.canReset
              ? null
              : controller.isAtIntervalStart
              ? () => _confirmResetRounds(context)
              : controller.reset,
        ),
        const SizedBox(width: 16),
        // Shrinks below 148dp on narrow screens or large display sizes.
        Flexible(
          child: PrimaryButton(
            label: primaryLabel,
            isRunning: isRunning,
            onPressed: isRunning ? controller.pause : controller.startOrResume,
          ),
        ),
        const SizedBox(width: 16),
        CircleButton(
          icon: Icons.skip_next,
          label: 'Skip',
          onPressed: () => _skip(context),
        ),
      ],
    );
  }

  void _skip(BuildContext context) {
    final saved = controller.startedFocusTime;
    controller.skip();
    // Under a minute reads as "0m saved"; say nothing then.
    if (saved == null || saved.inMinutes < 1) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Focus skipped · ${formatDuration(saved)} saved'),
        ),
      );
  }

  Future<void> _confirmResetRounds(BuildContext context) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Start over?',
      message: 'This takes you back to round 1. Sessions you already finished stay in your stats.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Start over',
    );
    if (confirmed) await controller.resetRounds();
  }
}
