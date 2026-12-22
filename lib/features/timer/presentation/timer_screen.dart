import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/sound_ids.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/segmented_bar.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../settings/presentation/widgets/sound_sheets.dart';
import '../../stats/presentation/stats_controller.dart';
import '../domain/timer_models.dart';
import 'timer_controller.dart';
import 'widgets/circular_timer_ring.dart';
import 'widgets/tag_selector_pill.dart';
import 'widgets/tag_selector_sheet.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({
    super.key,
    required this.controller,
    required this.statsController,
    required this.settingsController,
  });

  final TimerController controller;

  /// Opens the focus sound sheet from the headphones button.
  final SettingsController settingsController;

  /// Source of today's focus total for the goal caption.
  final StatsController statsController;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  static const _modeItems = [
    SegmentedBarItem(value: SessionType.focus, label: 'Focus'),
    SegmentedBarItem(value: SessionType.shortBreak, label: 'Short Break'),
    SegmentedBarItem(value: SessionType.longBreak, label: 'Long Break'),
  ];

  StreamSubscription<String>? _announcements;

  /// Last state-change message. A live region reads it out when it changes,
  /// which Android prefers to announcement events.
  final _announcement = ValueNotifier('');

  @override
  void initState() {
    super.initState();
    _announcements = widget.controller.announcements.listen(
      (message) => _announcement.value = message,
    );
  }

  @override
  void dispose() {
    _announcements?.cancel();
    _announcement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _buildScreen(context),
      // One pixel, so TalkBack does not skip it as empty.
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: 1,
        child: ValueListenableBuilder(
          valueListenable: _announcement,
          builder: (context, message, _) => Semantics(
            liveRegion: true,
            label: message,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ],
  );

  Widget _buildScreen(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final isRunning = state.status == TimerStatus.running;
        final soundId = controller.settings.ambientId;
        final sound = soundId == noSoundId
            ? null
            : AmbientService.sounds[soundId];
        return LayoutBuilder(
          builder: (context, constraints) {
            final ringSize = _ringSize(constraints);
            return CustomScrollView(
              slivers: [
                // Fills the viewport when it fits, scrolls when it doesn't.
                // Padding sits inside: a SliverPadding around it would add
                // the bottom inset past the viewport and always scroll.
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.screenPadding,
                      vertical: 16,
                    ),
                    child: Column(
                      children: [
                        SegmentedBar<SessionType>(
                          items: _modeItems,
                          selected: state.sessionType,
                          onSelected: isRunning
                              ? null
                              : controller.selectSessionType,
                        ),
                        const SizedBox(height: 16),
                        // Same 48dp row as before, so the ring budget is
                        // unchanged.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: TagSelectorPill(
                                tag: controller.activeTag,
                                onTap: controller.isTagLocked
                                    ? null
                                    : () => showTagSelectorSheet(
                                        context,
                                        controller,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _CircleButton(
                              icon: sound == null
                                  ? Icons.headphones_outlined
                                  : Icons.headphones,
                              label: 'Focus sound: ${sound ?? 'None'}. Change',
                              onPressed: () => showAmbientSheet(
                                context,
                                widget.settingsController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _GoalCaption(
                          stats: widget.statsController,
                          goal: controller.settings.dailyGoal,
                        ),
                        const SizedBox(height: 32),
                        // Ring and controls share the remaining height,
                        // centered, so spare space is balanced above and below.
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _TimerRing(
                                controller: controller,
                                size: ringSize,
                              ),
                              const SizedBox(height: 32),
                              _Controls(controller: controller),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Largest ring that fits the content width and the height left by the
  /// other controls, capped at [CircularTimerRing.maxSize]. Width is a hard
  /// limit. Height may push it no lower than [CircularTimerRing.minSize]; on
  /// screens shorter than that the page scrolls instead of overflowing.
  static double _ringSize(BoxConstraints constraints) {
    // Vertical padding, mode bar, tag pill, goal caption, controls and the
    // gaps between.
    const fixedHeight = 32 + 48 + 16 + 48 + 8 + 16 + 32 + 32 + 56;
    final byWidth = constraints.maxWidth - 2 * AppTheme.screenPadding;
    final byHeight = math.max(
      constraints.maxHeight - fixedHeight,
      CircularTimerRing.minSize,
    );
    return math.min(math.min(byWidth, byHeight), CircularTimerRing.maxSize);
  }
}

/// "Today 1h 15m of 1h 40m", with words as well as numbers when met.
class _GoalCaption extends StatelessWidget {
  const _GoalCaption({required this.stats, required this.goal});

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
              'Today: ${spokenDuration(done)} of ${spokenDuration(goal)}'
              '${met ? ', goal met' : ''}',
          excludeSemantics: true,
          child: Text(
            'Today ${formatDuration(done)} of ${formatDuration(goal)}'
            '${met ? ' · Goal met' : ''}',
            style: type.captionMono,
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
}

class _TimerRing extends StatelessWidget {
  const _TimerRing({required this.controller, required this.size});

  final TimerController controller;
  final double size;

  /// The countdown changes every second; nothing else on the screen does.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.secondTicks,
    builder: (context, _) => _ring(context),
  );

  Widget _ring(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final state = controller.state;
    final remainingMs = controller.displayRemainingMs;
    final scale = size / CircularTimerRing.specSize;
    // A break shows the round that follows it; after the long break, a new
    // cycle.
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
        color: state.sessionType == SessionType.focus
            ? colors.accentFocus
            : colors.accentBreak,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatCountdown(remainingMs),
                // display.timer is specified for the 260dp ring; digits scale
                // with the ring so the proportions stay the same.
                style: type.displayTimer.copyWith(
                  fontSize: type.displayTimer.fontSize! * scale,
                  letterSpacing: type.displayTimer.letterSpacing! * scale,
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
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller});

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
        _CircleButton(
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
          child: _PrimaryPill(
            label: primaryLabel,
            isRunning: isRunning,
            onPressed: isRunning ? controller.pause : controller.startOrResume,
          ),
        ),
        const SizedBox(width: 16),
        _CircleButton(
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
      message:
          'This takes you back to round 1. Sessions you already finished '
          'stay in your stats.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Start over',
    );
    if (confirmed) await controller.resetRounds();
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    // The Semantics label already names the button for screen readers.
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: colors.bgSurface,
          shape: CircleBorder(side: BorderSide(color: colors.borderSubtle)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox.square(
              dimension: AppTheme.minTouchTarget,
              child: Icon(
                icon,
                color: enabled ? colors.textPrimary : colors.borderInteractive,
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryPill extends StatelessWidget {
  const _PrimaryPill({
    required this.label,
    required this.isRunning,
    required this.onPressed,
  });

  final String label;
  final bool isRunning;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: isRunning ? colors.bgSurfaceElevated : colors.accentFocus,
          shape: StadiumBorder(
            side: isRunning
                ? BorderSide(color: colors.borderInteractive)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 148,
              height: 56,
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodyPrimary.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isRunning
                        ? colors.textPrimary
                        : colors.accentFocusOnFill,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
