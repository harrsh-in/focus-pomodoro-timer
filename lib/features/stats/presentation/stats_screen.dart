import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/clock_format.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_bar.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../core/widgets/tag_dot.dart';
import '../../timer/domain/timer_models.dart';
import '../data/stats_repository.dart';
import '../domain/stats_models.dart';
import 'stats_controller.dart';
import 'widgets/cycle_card.dart';
import 'widgets/focus_heatmap.dart';
import 'widgets/session_history_tile.dart';
import 'widgets/weekly_focus_chart.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({
    super.key,
    required this.controller,
    required this.dailyTarget,
    required this.onStartFocusing,
  });

  final StatsController controller;
  final Duration dailyTarget;

  /// Empty-state action: switches to the Timer tab.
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

  StatsController get controller => widget.controller;
  Duration get dailyTarget => widget.dailyTarget;
  VoidCallback get onStartFocusing => widget.onStartFocusing;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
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
            if (summary != null)
              ..._tab == _StatsTab.overview
                  ? _overview(context, summary)
                  : _history(context),
          ],
        );
      },
    );
  }

  List<Widget> _overview(BuildContext context, StatsSummary summary) {
    final type = AppTypography.of(context);
    return [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Focus today',
                value: formatDuration(Duration(seconds: summary.todayFocusSec)),
                spokenValue: spokenDuration(
                  Duration(seconds: summary.todayFocusSec),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiCard(
                label: 'Sessions today',
                value: '${summary.todaySessions}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiCard(
                label: 'Streak',
                value: '${summary.streakDays}d',
                spokenValue:
                    '${summary.streakDays} '
                    '${summary.streakDays == 1 ? 'day' : 'days'}',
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
              today: DateTime(
                controller.loadedAt.year,
                controller.loadedAt.month,
                controller.loadedAt.day,
              ),
              goal: dailyTarget,
              selected: controller.selectedDay,
              onSelect: controller.selectDay,
            ),
            const Divider(height: 24),
            _dayPanel(context, summary),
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
        SurfaceCard(child: _TagBreakdown(totals: summary.tagBreakdown)),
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
    ];
  }

  /// Previous and next buttons step one day, so the small heatmap cells never
  /// need a precise tap.
  Widget _dayPanel(BuildContext context, StatsSummary summary) {
    final type = AppTypography.of(context);
    final colors = AppColors.of(context);
    final day = controller.selectedDay;
    final total = summary.dayTotals[FocusSessionRecord.formatDayKey(day)];
    final today = DateTime(
      controller.loadedAt.year,
      controller.loadedAt.month,
      controller.loadedAt.day,
    );
    final first = summary.dayTotals.isEmpty
        ? today
        : DateTime.parse(summary.dayTotals.keys.reduce(_earlier));
    DateTime step(int days) => DateTime(day.year, day.month, day.day + days);
    final title = formatDayHeader(day, controller.loadedAt);
    final text = total == null
        ? '$title · No focus'
        : '$title · ${formatDuration(Duration(seconds: total.sec))} · '
              '${total.n} ${total.n == 1 ? 'session' : 'sessions'}';
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: day.isAfter(first)
                  ? () => controller.selectDay(step(-1))
                  : null,
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              color: colors.textPrimary,
              disabledColor: colors.borderInteractive,
            ),
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: type.bodyPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: day.isBefore(today)
                  ? () => controller.selectDay(step(1))
                  : null,
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              color: colors.textPrimary,
              disabledColor: colors.borderInteractive,
            ),
          ],
        ),
        for (final entry in controller.dayEntries)
          SessionHistoryTile(
            entry: entry,
            onDelete: () => _confirmDelete(context, entry),
          ),
      ],
    );
  }

  static String _earlier(String a, String b) => a.compareTo(b) <= 0 ? a : b;

  /// Cycles by day, newest first.
  List<Widget> _history(BuildContext context) {
    final type = AppTypography.of(context);
    final days = controller.historyDays;
    if (days.isEmpty) return [_EmptyState(onStartFocusing: onStartFocusing)];
    return [
      for (final day in days) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(
              formatDayHeader(day.day, controller.loadedAt),
              style: type.bodySecondary,
            ),
          ),
        ),
        for (final cycle in day.cycles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CycleCard(
              cycle: cycle,
              onDelete: (e) => _confirmDelete(context, e),
            ),
          ),
      ],
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Showing the last ${StatsRepository.historyDays} days. '
          'Tap a day on the heatmap for older days.',
          style: type.bodySecondary,
        ),
      ),
    ];
  }

  /// Names the interval: "25m Coding session", "skipped short break", ...
  String _deleteTitle(BuildContext context, HistoryEntry e) {
    final run = formatDuration(Duration(seconds: e.durationSec));
    final tag = e.tagName == null ? '' : '${e.tagName} ';
    final what = switch ((e.sessionType, e.outcome)) {
      (SessionType.focus, SessionOutcome.completed) => '$run ${tag}session',
      (_, SessionOutcome.completed) =>
        '$run ${e.sessionType.label.toLowerCase()}',
      _ => '${e.outcome.name} ${e.sessionType.label.toLowerCase()}',
    };
    return 'Delete $what (${formatClock(context, e.start)})?';
  }

  Future<void> _confirmDelete(BuildContext context, HistoryEntry entry) async {
    final counted =
        entry.sessionType == SessionType.focus &&
        entry.outcome == SessionOutcome.completed;
    final confirmed = await confirmDialog(
      context,
      title: _deleteTitle(context, entry),
      message:
          'This removes it from your ${counted ? 'stats' : 'history'}. '
          'It cannot be undone.',
      cancelLabel: 'Keep',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await controller.deleteSession(entry.id);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onStartFocusing});

  final VoidCallback onStartFocusing;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return SurfaceCard(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Text('No focus sessions yet', style: type.bodyPrimary),
            const SizedBox(height: 4),
            Text(
              'Finished sessions will show up here.',
              style: type.bodySecondary,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onStartFocusing,
              child: const Text('Start focusing'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, this.spokenValue});

  final String label;
  final String value;
  final String? spokenValue;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return Semantics(
      label: '$label: ${spokenValue ?? value}',
      excludeSemantics: true,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: type.headingScreen.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
            const SizedBox(height: 4),
            // Three cards share a narrow row; never break a label mid-word.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, maxLines: 1, style: type.bodySecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagBreakdown extends StatelessWidget {
  const _TagBreakdown({required this.totals});

  final List<TagTotal> totals;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final total = totals.fold<int>(0, (sum, t) => sum + t.focusSec);
    Color colorOf(TagTotal t) =>
        t.colorHex == null ? colors.borderInteractive : colors.tag(t.colorHex!);
    // Rounded per tag; may not sum to exactly 100.
    int percentOf(TagTotal t) => (t.focusSec * 100 / total).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('BY TAG', bottomPadding: 12),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                // Childless ColoredBox takes the smallest height it is
                // allowed; stretch makes each segment fill the 8dp strip.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final t in totals)
                    Expanded(
                      flex: t.focusSec,
                      child: ColoredBox(color: colorOf(t)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final t in totals)
              Semantics(
                label: '${t.name}: ${percentOf(t)} percent',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TagDot(color: colorOf(t)),
                    const SizedBox(width: 6),
                    Text(t.name, style: type.bodySecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${percentOf(t)}%',
                      style: type.bodySecondary.copyWith(
                        color: colors.textPrimary,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
