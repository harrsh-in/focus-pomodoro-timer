import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/heatmap.dart';
import '../../domain/stats_models.dart';
import 'heat_fill.dart';
import 'heatmap_geometry.dart';

class HeatmapPainter extends CustomPainter {
  const HeatmapPainter({
    required this.geometry,
    required this.days,
    required this.goalSec,
    required this.selected,
    required this.isYear,
    required this.colors,
    required this.labelStyle,
  });

  final HeatmapGeometry geometry;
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
    final radius = Radius.circular(isYear ? 2 : 3);
    final fill = Paint();
    final line = Paint()..style = PaintingStyle.stroke;
    var lastLabel = -3;

    for (var column = 0; column < geometry.weeks.length; column++) {
      // A month name above the column where the month starts; never closer than 3 columns to the previous name.
      final monthChanged =
          column == 0 ||
          geometry.weeks[column].month != geometry.weeks[column - 1].month;
      if (monthChanged && column - lastLabel >= 3) {
        lastLabel = column;
        final text = TextPainter(
          text: TextSpan(
            text: monthShort(geometry.weeks[column]),
            style: labelStyle,
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final left = math.min(
          geometry.rect(column, 0).left,
          size.width - text.width,
        );
        text.paint(canvas, Offset(left, HeatmapGeometry.pad));
      }

      for (var row = 0; row < 7; row++) {
        final day = geometry.day(column, row);
        if (day.isAfter(geometry.today)) continue;
        final rrect = RRect.fromRectAndRadius(
          geometry.rect(column, row),
          radius,
        );
        final level = _level(day);
        if (level == 0) {
          canvas.drawRRect(
            rrect.deflate(0.5),
            line
              ..color = colors.borderSubtle
              ..strokeWidth = 1,
          );
        } else {
          canvas.drawRRect(rrect, fill..color = heatFill(colors, level));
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
        } else if (day == geometry.today) {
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

  // Read only on purpose: cells are smaller than 48dp, so they carry no tap action. The day panel's previous and next buttons select days.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final nodes = <CustomPainterSemantics>[];
    for (var column = 0; column < geometry.weeks.length; column++) {
      if (isYear) {
        nodes.add(_node(_weekRect(column), _weekLabel(column)));
        continue;
      }
      for (var row = 0; row < 7; row++) {
        final day = geometry.day(column, row);
        if (day.isAfter(geometry.today)) continue;
        nodes.add(_node(geometry.rect(column, row), _dayLabel(day)));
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

  Rect _weekRect(int column) => Rect.fromLTRB(
    geometry.rect(column, 0).left,
    geometry.top,
    geometry.rect(column, 0).right,
    geometry.height - HeatmapGeometry.pad,
  );

  String _dayLabel(DateTime day) {
    final total = days[FocusSessionRecord.formatDayKey(day)];
    final name = formatDayShort(day);
    if (total == null) return '$name: no focus';
    final met = goalSec > 0 && total.sec >= goalSec;
    return '$name: ${spokenDuration(Duration(seconds: total.sec))}, ${countOf(total.sessions, 'session')}${met ? ', goal met' : ''}';
  }

  String _weekLabel(int column) {
    var sec = 0;
    var active = 0;
    for (var row = 0; row < 7; row++) {
      final total =
          days[FocusSessionRecord.formatDayKey(geometry.day(column, row))];
      if (total == null) continue;
      sec += total.sec;
      active++;
    }
    return 'Week of ${formatDayShort(geometry.weeks[column])}: ${spokenDuration(Duration(seconds: sec))}, ${countOf(active, 'active day')}';
  }

  @override
  bool shouldRepaint(HeatmapPainter oldDelegate) =>
      !identical(oldDelegate.days, days) ||
      oldDelegate.goalSec != goalSec ||
      oldDelegate.selected != selected ||
      oldDelegate.isYear != isYear ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.geometry.cell != geometry.cell ||
      oldDelegate.geometry.today != geometry.today ||
      oldDelegate.colors != colors;

  @override
  bool shouldRebuildSemantics(HeatmapPainter oldDelegate) =>
      shouldRepaint(oldDelegate);
}
