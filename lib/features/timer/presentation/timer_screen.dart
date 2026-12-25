import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/domain/timer_models.dart';
import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/sound_ids.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/segmented_bar.dart';
import 'timer_controller.dart';
import 'widgets/announcement_region.dart';
import 'widgets/circle_button.dart';
import 'widgets/circular_timer_ring.dart';
import 'widgets/tag_selector_pill.dart';
import 'widgets/tag_selector_sheet.dart';
import 'widgets/timer_controls.dart';
import 'widgets/timer_ring.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({
    super.key,
    required this.controller,
    required this.goalCaption,
    required this.onChooseSound,
  });

  static const _modeItems = [
    SegmentedBarItem(value: SessionType.focus, label: 'Focus'),
    SegmentedBarItem(value: SessionType.shortBreak, label: 'Short Break'),
    SegmentedBarItem(value: SessionType.longBreak, label: 'Long Break'),
  ];

  final TimerController controller;

  // Today's focus against the goal. It comes from Stats, so the app shell passes it in.
  final Widget goalCaption;

  // Opens the focus sound sheet, which belongs to Settings.
  final VoidCallback onChooseSound;

  @override
  Widget build(BuildContext context) => AnnouncementRegion(
    messages: controller.announcements,
    child: ListenableBuilder(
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
                // Fills the viewport when it fits, scrolls when it doesn't. Padding sits inside: a SliverPadding around it would add the bottom inset past the viewport and always scroll.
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
                        // Same 48dp row as before, so the ring budget is unchanged.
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
                            CircleButton(
                              icon: sound == null
                                  ? Icons.headphones_outlined
                                  : Icons.headphones,
                              label: 'Focus sound: ${sound ?? 'None'}. Change',
                              onPressed: onChooseSound,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        goalCaption,
                        const SizedBox(height: 32),
                        // Ring and controls share the remaining height, centered, so spare space is balanced above and below.
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // The countdown changes every second; nothing else on the screen does.
                              ListenableBuilder(
                                listenable: controller.secondTicks,
                                builder: (context, _) => TimerRing(
                                  controller: controller,
                                  size: ringSize,
                                ),
                              ),
                              const SizedBox(height: 32),
                              TimerControls(controller: controller),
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
    ),
  );

  // Largest ring that fits the content width and the height left by the other controls, capped at [CircularTimerRing.maxSize]. Width is a hard limit. Height may push it no lower than [CircularTimerRing.minSize]; on screens shorter than that the page scrolls instead of overflowing.
  static double _ringSize(BoxConstraints constraints) {
    // Vertical padding, mode bar, tag pill, goal caption, controls and the gaps between.
    const fixedHeight = 32 + 48 + 16 + 48 + 8 + 16 + 32 + 32 + 56;
    final byWidth = constraints.maxWidth - 2 * AppTheme.screenPadding;
    final byHeight = math.max(
      constraints.maxHeight - fixedHeight,
      CircularTimerRing.minSize,
    );
    return math.min(math.min(byWidth, byHeight), CircularTimerRing.maxSize);
  }
}
