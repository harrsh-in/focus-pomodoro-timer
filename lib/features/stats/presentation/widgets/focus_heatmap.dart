import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/segmented_bar.dart';
import '../../../timer/domain/timer_models.dart';
import '../../domain/stats_models.dart';
import '../../domain/heatmap.dart';

/// Focus per day as a grid of week columns (Monday first) with the day's
/// level against the daily goal, a legend and a summary line.
class FocusHeatmap extends StatefulWidget {
  const FocusHeatmap({
    super.key,
    required this.days,
    required this.today,
    required this.goal,
    required this.selected,
    required this.onSelect,
  });

  final Map<String, DayFocus> days;

  /// Local midnight of today.
  final DateTime today;
  final Duration goal;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  State<FocusHeatmap> createState() => _FocusHeatmapState();
}

class _FocusHeatmapState extends State<FocusHeatmap> {
  static const _labelWidth = 28.0;
  static const _rangeItems = [
    SegmentedBarItem(value: HeatmapRange.weeks12, label: '12 weeks'),
    SegmentedBarItem(value: HeatmapRange.year, label: 'Year'),
  ];

  var _range = HeatmapRange.weeks12;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('FOCUS DAYS'),
        SegmentedBar<HeatmapRange>(
          items: _rangeItems,
          selected: _range,
          onSelected: (range) => setState(() => _range = range),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) => _grid(constraints)),
        const SizedBox(height: 8),
        _Legend(goal: widget.goal),
        const SizedBox(height: 8),
        Text(_summary(), style: type.bodySecondary),
      ],
    );
  }

  Widget _grid(BoxConstraints constraints) {
    final weeks = heatmapWeeks(widget.today, _range.weeks);
    final isYear = _range == HeatmapRange.year;
    // 12 weeks fill the card; a year uses fixed small cells and scrolls.
    final cell = isYear
        ? 12.0
        : math.max(
            8.0,
            (constraints.maxWidth -
                    _labelWidth -
                    2 * _Geometry.pad -
                    _Geometry.gap * (weeks.length - 1)) /
                weeks.length,
          );
    final geometry = _Geometry(weeks: weeks, today: widget.today, cell: cell);
    final grid = SizedBox(
      width: geometry.width,
      height: geometry.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (d) => widget.onSelect(geometry.snap(d.localPosition)),
        child: CustomPaint(
          painter: _HeatmapPainter(
            geometry: geometry,
            days: widget.days,
            goalSec: widget.goal.inSeconds,
            selected: widget.selected,
            isYear: isYear,
            colors: AppColors.of(context),
            labelStyle: AppTypography.of(context).captionMono,
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Focus heatmap, ${isYear ? 'last year' : 'last 12 weeks'}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _WeekdayLabels(geometry: geometry, width: _labelWidth),
          Expanded(
            child: isYear
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    // Opens at the right end, which is today.
                    reverse: true,
                    child: grid,
                  )
                : grid,
          ),
        ],
      ),
    );
  }

  String _summary() {
    if (widget.days.isEmpty) return 'Your focus days will fill in here.';
    var bestKey = '';
    var bestSec = 0;
    for (final MapEntry(:key, :value) in widget.days.entries) {
      // Ties go to the later day.
      if (value.sec > bestSec ||
          (value.sec == bestSec && key.compareTo(bestKey) > 0)) {
        bestKey = key;
        bestSec = value.sec;
      }
    }
    final best = formatDayShort(DateTime.parse(bestKey));
    return '${widget.days.length} active days · '
        'Best: $best (${formatDuration(Duration(seconds: bestSec))}) · '
        'Longest streak ${longestStreak(widget.days.keys)}d';
  }
}

/// Cell positions and tap snapping for the grid. Week columns run left to
/// right, weekday rows top to bottom, below a row for month names.
class _Geometry {
  const _Geometry({
    required this.weeks,
    required this.today,
    required this.cell,
  });

  static const gap = 3.0;
  static const pad = 2.0; // room for the outline drawn outside a cell
  static const headerHeight = 16.0;

  final List<DateTime> weeks;
  final DateTime today;
  final double cell;

  double get top => pad + headerHeight;
  double get width => 2 * pad + weeks.length * cell + (weeks.length - 1) * gap;
  double get height => top + 7 * cell + 6 * gap + pad;

  Rect rect(int col, int row) => Rect.fromLTWH(
    pad + col * (cell + gap),
    top + row * (cell + gap),
    cell,
    cell,
  );

  DateTime day(int col, int row) =>
      DateTime(weeks[col].year, weeks[col].month, weeks[col].day + row);

  /// The cell whose centre is nearest [p]; never later than today.
  DateTime snap(Offset p) {
    final col = ((p.dx - pad - cell / 2) / (cell + gap)).round().clamp(
      0,
      weeks.length - 1,
    );
    final row = ((p.dy - top - cell / 2) / (cell + gap)).round().clamp(0, 6);
    final picked = day(col, row);
    return picked.isAfter(today) ? today : picked;
  }
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter({
    required this.geometry,
    required this.days,
    required this.goalSec,
    required this.selected,
    required this.isYear,
    required this.colors,
    required this.labelStyle,
  });

  final _Geometry geometry;
  final Map<String, DayFocus> days;
  final int goalSec;
  final DateTime selected;
  final bool isYear;
  final AppColors colors;
  final TextStyle labelStyle;

  int _level(DateTime day) =>
      heatLevel(days[FocusSessionRecord.formatDayKey(day)]?.sec ?? 0, goalSec);

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final radius = Radius.circular(isYear ? 2 : 3);
    final fill = Paint();
    final line = Paint()..style = PaintingStyle.stroke;
    var lastLabel = -3;

    for (var col = 0; col < g.weeks.length; col++) {
      // A month name above the column where the month starts; never closer
      // than 3 columns to the previous name.
      final monthChanged =
          col == 0 || g.weeks[col].month != g.weeks[col - 1].month;
      if (monthChanged && col - lastLabel >= 3) {
        lastLabel = col;
        final text = TextPainter(
          text: TextSpan(text: monthShort(g.weeks[col]), style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = math.min(g.rect(col, 0).left, size.width - text.width);
        text.paint(canvas, Offset(x, _Geometry.pad));
      }

      for (var row = 0; row < 7; row++) {
        final day = g.day(col, row);
        if (day.isAfter(g.today)) continue;
        final rrect = RRect.fromRectAndRadius(g.rect(col, row), radius);
        final level = _level(day);
        if (level == 0) {
          canvas.drawRRect(
            rrect.deflate(0.5),
            line
              ..color = colors.borderSubtle
              ..strokeWidth = 1,
          );
        } else {
          canvas.drawRRect(rrect, fill..color = heatFill(colors, level)!);
          if (level == 3) {
            canvas.drawCircle(
              rrect.center,
              1.5,
              fill..color = colors.bgSurface,
            );
          }
        }
        // Outlines sit just outside the cell so they show on any fill.
        if (day == selected) {
          canvas.drawRRect(
            rrect.inflate(1.5),
            line
              ..color = colors.textPrimary
              ..strokeWidth = 2,
          );
        } else if (day == g.today) {
          canvas.drawRRect(
            rrect.inflate(1),
            line
              ..color = colors.textSecondary
              ..strokeWidth = 1,
          );
        }
      }
    }
  }

  /// Read only on purpose: cells are smaller than 48dp, so they carry no tap
  /// action. The day panel's previous and next buttons select days.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final g = geometry;
    final nodes = <CustomPainterSemantics>[];
    for (var col = 0; col < g.weeks.length; col++) {
      if (isYear) {
        nodes.add(_node(_weekRect(col), _weekLabel(col)));
        continue;
      }
      for (var row = 0; row < 7; row++) {
        final day = g.day(col, row);
        if (day.isAfter(g.today)) continue;
        nodes.add(_node(g.rect(col, row), _dayLabel(day)));
      }
    }
    return nodes;
  };

  CustomPainterSemantics _node(Rect rect, String label) =>
      CustomPainterSemantics(
        rect: rect,
        properties: SemanticsProperties(
          label: label,
          textDirection: TextDirection.ltr,
        ),
      );

  Rect _weekRect(int col) => Rect.fromLTRB(
    geometry.rect(col, 0).left,
    geometry.top,
    geometry.rect(col, 0).right,
    geometry.height - _Geometry.pad,
  );

  String _dayLabel(DateTime day) {
    final total = days[FocusSessionRecord.formatDayKey(day)];
    final name = formatDayShort(day);
    if (total == null) return '$name: no focus';
    final met = goalSec > 0 && total.sec >= goalSec;
    return '$name: ${spokenDuration(Duration(seconds: total.sec))}, '
        '${total.n} ${total.n == 1 ? 'session' : 'sessions'}'
        '${met ? ', goal met' : ''}';
  }

  String _weekLabel(int col) {
    var sec = 0;
    var active = 0;
    for (var row = 0; row < 7; row++) {
      final total =
          days[FocusSessionRecord.formatDayKey(geometry.day(col, row))];
      if (total == null) continue;
      sec += total.sec;
      active++;
    }
    return 'Week of ${formatDayShort(geometry.weeks[col])}: '
        '${spokenDuration(Duration(seconds: sec))}, '
        '$active active ${active == 1 ? 'day' : 'days'}';
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      !identical(old.days, days) ||
      old.goalSec != goalSec ||
      old.selected != selected ||
      old.isYear != isYear ||
      old.labelStyle != labelStyle ||
      old.geometry.cell != geometry.cell ||
      old.geometry.today != geometry.today ||
      old.colors != colors;

  @override
  bool shouldRebuildSemantics(_HeatmapPainter old) => shouldRepaint(old);
}

/// Fill for a heat level 1 to 3, in neutral tokens only; null for level 0.
Color? heatFill(AppColors colors, int level) => switch (level) {
  1 => colors.borderInteractive,
  2 => colors.textSecondary,
  3 => colors.textPrimary,
  _ => null,
};

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels({required this.geometry, required this.width});

  final _Geometry geometry;
  final double width;

  static const _names = {0: 'Mon', 2: 'Wed', 4: 'Fri'};

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.of(context).captionMono;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            SizedBox(height: geometry.top),
            for (var row = 0; row < 7; row++)
              Padding(
                padding: EdgeInsets.only(bottom: row < 6 ? _Geometry.gap : 0),
                child: SizedBox(
                  height: geometry.cell,
                  child: _names[row] == null
                      ? null
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(_names[row]!, style: style),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Swatches with the real thresholds, so colour is never the only key.
class _Legend extends StatelessWidget {
  const _Legend({required this.goal});

  final Duration goal;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    // Whole minutes: sessions are whole minutes, so the labels match
    // heatLevel exactly.
    final half = formatDuration(
      Duration(minutes: (goal.inSeconds / 120).ceil()),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final (level, text) in [
          (0, '0'),
          (1, '<$half'),
          (2, '$half+'),
          (3, '${formatDuration(goal)} goal'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Swatch(level: level),
              const SizedBox(width: 4),
              Text(text, style: type.captionMono),
            ],
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: 12,
      height: 12,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: heatFill(colors, level),
        borderRadius: BorderRadius.circular(3),
        border: level == 0 ? Border.all(color: colors.borderSubtle) : null,
      ),
      child: level == 3
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.bgSurface,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 3),
            )
          : null,
    );
  }
}
