import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/section_header.dart';
import '../../timer/domain/timer_models.dart';
import '../../timer/presentation/widgets/tag_selector_sheet.dart';
import '../data/stats_repository.dart';
import 'stats_controller.dart';
import 'widgets/focus_heatmap.dart';
import 'widgets/session_history_tile.dart';
import 'widgets/weekly_focus_chart.dart';

class StatsScreen extends StatelessWidget {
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
            if (summary != null) ..._content(context, summary),
          ],
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, StatsSummary summary) {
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
      _Card(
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
      _Card(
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
        _Card(child: _TagBreakdown(totals: summary.tagBreakdown)),
      ],
      const SizedBox(height: 24),
      if (summary.history.isEmpty)
        _EmptyState(onStartFocusing: onStartFocusing)
      else ...[
        const SectionHeader('HISTORY'),
        ..._history(context, summary.history),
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

  List<Widget> _history(BuildContext context, List<HistoryEntry> entries) {
    final type = AppTypography.of(context);
    final widgets = <Widget>[];
    String? currentDay;
    for (final entry in entries) {
      if (entry.localDayKey != currentDay) {
        currentDay = entry.localDayKey;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                formatDayHeader(
                  DateTime.parse(entry.localDayKey),
                  controller.loadedAt,
                ),
                style: type.bodySecondary,
              ),
            ),
          ),
        );
      }
      widgets.add(
        SessionHistoryTile(
          entry: entry,
          onDelete: () => _confirmDelete(context, entry),
        ),
      );
    }
    return widgets;
  }

  Future<void> _confirmDelete(BuildContext context, HistoryEntry entry) async {
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete ${formatDuration(Duration(seconds: entry.durationSec))} '
          '${entry.tagName == null ? '' : '${entry.tagName} '}session '
          '(${formatStart(context, entry)})?',
        ),
        content: const Text(
          'This removes it from your stats. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.statusDanger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await controller.deleteSession(entry.id);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onStartFocusing});

  final VoidCallback onStartFocusing;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return _Card(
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

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppTheme.cardPadding),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: child,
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
      child: _Card(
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
